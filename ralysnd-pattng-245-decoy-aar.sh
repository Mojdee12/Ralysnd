#!/usr/bin/env bash
# Decoy aar rebuild for Ralysnd V2Ray on PattNG 2.4.5-P80.
# Run on the BUILD SERVER only (NOT the sandbox: no Go there).
# Based on ~/workspace/pattng/CHECKLIST-xray-decoy.md section 2, updated for
# 2.4.5: AndroidLibXrayLite a746c541 (the gitlink 2.4.5 pins), same decoy
# fork replace pseudo-version v0.0.0-20261110185652-58702c9f4461.
# The fork commit 58702c9f sits on Xray-core 676eaf66f8f0, exactly the core
# 2.4.5 uses, so the replace is a clean swap.
#
# Usage:  bash ralysnd-pattng-245-decoy-aar.sh [APP_TREE]
#   APP_TREE defaults to ~/pattng-245 (the fresh 2.4.5 tree with the patch
#   applied). The finished aar is placed at
#   $APP_TREE/V2rayNG/app/libs/libv2ray.aar
# Exit non-zero on any failed verification; do not proceed to the app build
# if this script fails.
set -euo pipefail

APP_TREE="${1:-$HOME/pattng-245}"
AAR_SRC_DIR="$HOME/xray-decoy-aar-245"
ANDROID_SDK="${ANDROID_HOME:-$HOME/android-sdk}"
FORK_PSEUDO="v0.0.0-20261110185652-58702c9f4461"
UPSTREAM_REPLACE="replace github.com/xtls/xray-core => github.com/patterniha/xray-core v0.0.0-20261201165146-15494e07126f"
DECOY_REPLACE="replace github.com/xtls/xray-core => github.com/PdYrust/Xray-decoy $FORK_PSEUDO"

echo "== 0. Toolchain =="
go version            # must be >= 1.27
ls "$ANDROID_SDK/ndk/"      # NDK 30 must be present; note the exact dir name
ls "$ANDROID_SDK/platforms/"  # android-29 needed for the bind (see step 1)
NDK_DIR="$(ls -d "$ANDROID_SDK"/ndk/30.* 2>/dev/null | head -n 1)"
if [ -z "$NDK_DIR" ]; then
  echo "ERROR: no ndk/30.* directory under $ANDROID_SDK" >&2
  exit 1
fi
echo "NDK: $NDK_DIR"
export ANDROID_HOME="$ANDROID_SDK"
export ANDROID_NDK_HOME="$NDK_DIR"
export PATH="$PATH:/usr/local/go/bin"

echo "== 1. android-29 platform (bind MUST use -androidapi 29) =="
# Binding with 34 would raise the aar's minSdk to 34 and silently raise the
# app's effective minSdk (app minSdk is 29). If this download fails, bind
# with -androidapi 34 instead and FLAG the minSdk raise in the delivery.
"$ANDROID_SDK/cmdline-tools/latest/bin/sdkmanager" "platforms;android-29"

echo "== 2. AndroidLibXrayLite a746c541 (the revision 2.4.5 pins) =="
if [ -d "$AAR_SRC_DIR/.git" ]; then
  cd "$AAR_SRC_DIR"
  git fetch origin
else
  rm -rf "$AAR_SRC_DIR"
  git clone https://github.com/2dust/AndroidLibXrayLite.git "$AAR_SRC_DIR"
  cd "$AAR_SRC_DIR"
fi
git checkout a746c541
git rev-parse HEAD   # must print a hash starting with a746c541

echo "== 3. Point the core at the decoy fork (the ONLY source change) =="
grep -F "$UPSTREAM_REPLACE" go.mod || {
  echo "ERROR: expected upstream replace line not found in go.mod" >&2
  grep '^replace' go.mod || true
  exit 1
}
sed -i "s|$UPSTREAM_REPLACE|$DECOY_REPLACE|" go.mod
grep '^replace' go.mod
# must print: replace github.com/xtls/xray-core => github.com/PdYrust/Xray-decoy v0.0.0-20261110185652-58702c9f4461
# (Go rejects the fork's tag v26.11.9 because its go.mod declares module
# github.com/xtls/xray-core with no /v26 suffix; the pseudo-version above
# points at the EXACT same code: tag v26.11.9 = commit 58702c9f4461, dated
# 2026-11-10T18:56:52Z.)

echo "== 4. Build the aar =="
which gomobile || go install golang.org/x/mobile/cmd/gomobile@latest
gomobile init
go mod tidy -v
go list -m github.com/xtls/xray-core
# must resolve to the decoy fork at pseudo-version $FORK_PSEUDO
gomobile bind -v -androidapi 29 -trimpath -ldflags='-s -w -buildid= -checklinkname=0' ./
ls -l libv2ray.aar

echo "== 5. Verify the aar carries the decoy code =="
rm -rf /tmp/aar-check-245
unzip -o libv2ray.aar -d /tmp/aar-check-245
strings /tmp/aar-check-245/jni/arm64-v8a/libgojni.so | grep -i decoy | head
# expect hits such as github.com/xtls/xray-core/app/decoy paths.
# If zero hits: STOP, do not place the aar, report the bind log.
DECOY_HITS="$(strings /tmp/aar-check-245/jni/arm64-v8a/libgojni.so | grep -ci decoy || true)"
if [ "${DECOY_HITS:-0}" -eq 0 ]; then
  echo "ERROR: no decoy strings in libgojni.so — aar is NOT a decoy build" >&2
  exit 1
fi
echo "decoy string hits in arm64 libgojni.so: $DECOY_HITS"

echo "== 6. Place it where the app expects it =="
mkdir -p "$APP_TREE/V2rayNG/app/libs"
cp libv2ray.aar "$APP_TREE/V2rayNG/app/libs/libv2ray.aar"
ls -l "$APP_TREE/V2rayNG/app/libs/libv2ray.aar"
sha256sum "$APP_TREE/V2rayNG/app/libs/libv2ray.aar"
echo "DONE. Next: run the tests + Gradle build per ralysnd-pattng-245-APPLY.md"
