# Ralysnd V2Ray 2.4.5 + Chumpy look — server apply + build steps

Base: PattNG **2.4.5-P80** (tag commit `3b6e3e8c`, published 2026-12-05).
Look: Chumpy layout, black-orange style (surfaces `#04060A`/`#121212`,
ember `#FF7A1A`). Rebase commit `d7c53fa1` + look commit `43cf8436`
in the work clone `~/workspace/pattng-245-work` (branch `my-releases`).
**Do NOT start this until the user has signed in to AWS** (parent arranges).

## Files

- Patch zip (82 files, project-relative paths):
  `~/workspace/ralysnd-pattng-245-chumpy-look.zip` — 456,961 bytes,
  SHA-256 `5bef2e624eda8c3e5bb312876e8463385688a10d4763c157e7d5c319f6e53382`
- Decoy aar rebuild script: `~/workspace/ralysnd-pattng-245-decoy-aar.sh`
- This file: `~/workspace/ralysnd-pattng-245-APPLY.md`
- Transfer branch (parent uploads the zip): GitHub `Mojdee12/Ralysnd`,
  branch `ralysnd-redesign-transfer`, `main` untouched.
  (Sandbox has no GitHub credential — the upload goes through the
  parent's browser task, as with all earlier transfers.)

## 1. Server choice

The old build server (`13.58.75.145`, main account) has the known-good
toolchain for this job: Go 1.27.3, NDK 30.0.16248370, gomobile under
`~/go/bin`, JDK 21 + JDK 17. BUT the main AWS account is currently
federation-blocked (Builder ID "project is currently inaccessible"),
so the server may be unreachable. The ember-build server (`16.16.115.24`,
new account) is reachable, but whether it has Go/NDK/gomobile is
**unverified** — the aar script checks the toolchain first and fails
clearly if anything is missing. Server choice is the parent's call;
do not install a fresh Go/NDK toolchain on ember-build without her word
if it turns out to be missing (that is a new-server change).

## 2. Fresh 2.4.5 tree + patch

Use a NEW directory — do NOT extract over the old `~/pattng` (2.3.15)
tree. Suggested: `~/pattng-245`.

```bash
cd ~
# Clean 2.4.5 source (tarball or git clone + checkout tag 2.4.5-P80).
# Verify the tag commit before proceeding:
git rev-parse HEAD   # must be 3b6e3e8c (or the tarball's equivalent tree)
git ls-tree HEAD AndroidLibXrayLite   # gitlink must be a746c541
# Pull the patch zip from the transfer branch (ralysnd-redesign-transfer),
# then extract over the tree (project-relative paths):
cd ~/pattng-245 && unzip -o ~/transfer/ralysnd-pattng-245-chumpy-look.zip
# The patch DELETES one file upstream kept:
rm -f V2rayNG/app/src/main/res/drawable-nodpi/ic_pattng_logo.png
# Sanity: 82 files extracted + 1 deletion. Spot-check the look files exist:
ls V2rayNG/app/src/main/java/com/v2ray/ang/ui/mobile/main/component/FloatingBottomBar.kt \
   V2rayNG/app/src/main/res/drawable/ic_home_24dp.xml
grep -c "FF7A1A" V2rayNG/app/src/main/java/com/v2ray/ang/ui/mobile/compose/Theme.kt
```

## 3. Decoy aar rebuild (must happen BEFORE the Gradle build)

```bash
bash ~/transfer/ralysnd-pattng-245-decoy-aar.sh ~/pattng-245
```

What it does (full recipe in the script; original recipe in
`~/workspace/pattng/CHECKLIST-xray-decoy.md` §2):
- Checks Go >= 1.27, NDK 30, installs `platforms;android-29`.
- Clones `2dust/AndroidLibXrayLite`, checks out **a746c541**.
- Changes the ONE replace line in `go.mod` from
  `github.com/patterniha/xray-core v0.0.0-20261201165146-15494e07126f`
  to `github.com/PdYrust/Xray-decoy v0.0.0-20261110185652-58702c9f4461`
  (same commit as fork tag v26.11.9; Go rejects the tag itself).
- `gomobile bind -androidapi 29`, verifies decoy strings inside
  arm64 `libgojni.so` (fails the script on zero hits), places the aar at
  `~/pattng-245/V2rayNG/app/libs/libv2ray.aar`.
- `libs/` is gitignored — the aar persists across pulls; it is NOT in
  the patch zip and must be rebuilt, never reused from the 2.3.15 build
  (that aar was built against `faad7a00` and is stale).

## 4. Tests + build (run from `~/pattng-245/V2rayNG/`)

Toolchain notes for 2.4.5: AGP 9.5.2, Kotlin 2.5.0, Gradle wrapper
9.9.3 (needs JDK 21, not 17), compileSdk 37. Detached `nohup`,
Gradle heap capped at 3 GB, as usual. Never run two builds at once
on one server.

```bash
cd ~/pattng-245/V2rayNG
export JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64   # adjust to the server's JDK 21 path
# New decoy tests first (6 tests), then the full suite — all must be green:
./gradlew :app:testFdroidDebugUnitTest --tests "*DecoyTargetTest*" --tests "*CoreConfigManagerTest*" --tests "*MainViewModelStatusTest*"
./gradlew :app:testFdroidDebugUnitTest
./gradlew :app:compileFdroidDebugKotlin
./gradlew :app:assembleFdroidDebug
```

## 5. Verify before delivery

- `apksigner verify` the APK (forkRelease-style unsigned builds must
  never be served — the fdroid debug build is signed by Gradle; verify
  anyway, standing rule since 2026-12-04).
- `aapt dump badging`: applicationId `com.ralysnd.v2ray.fdroid`,
  versionName `2.4.5`, versionCode from the flavor computation —
  **check it is higher than the installed 2.3.15 decoy build's
  5075501**, otherwise install-over fails (lower versionCode cannot
  install over a higher one). Report the exact code; do not bump
  anything without a decision.
- Record exact size + SHA-256, `curl -I` 200 on the served link.
- Serve under a **fresh link name** (standing rule — a reused link may
  be browser-cached).
- The APK is debug-signed: install over her release-signed builds may
  fail and need uninstall first — say so in the delivery (the 2.3.15
  decoy build she has is also debug-signed, so install-over it
  should work).

## 6. Device test (hers, after delivery)

- Home opens on the new Home tab: app name, status headline, status
  chip, one server card, wavy connect button. Servers tab = segmented
  rows with cookie tiles (selected row ember, tile spins while
  connected). Floating bar: tabs pill + gear pill; gear morphs to
  Settings / Routing / About.
- Decoy: add a custom config with a `decoy` block (or type `500GB`
  in the Decoy target field), select it — Decoy pill appears outlined
  above the connect button; connect — pill fills ember; normal traffic
  still works. (Full decoy test steps: checklist §7.)
- No map anywhere; no flag circles; globe icons in tiles.

## Not verified locally (sandbox limits)

- `Not run`: `./gradlew :app:testFdroidDebugUnitTest` (incl. the 3
  decoy test classes) — sandbox Gradle is broken for network tasks
  (no distribution/dependency cache, Java cannot download through the
  egress proxy). Server build is the compile + test proof.
- `Not run`: `./gradlew :app:compileFdroidDebugKotlin`,
  `:app:assembleFdroidDebug` — same reason.
- `Not run`: Playstore variants — delivered variant is fdroid only.
- `Not run`: emulator/device checks (home tab, floating-bar morph,
  cookie spin, decoy pill) — need the built APK on a device.
- What WAS verified locally: pre-build hunk check — every changed
  hunk re-read including import blocks (rebase + look); `git diff
  --check` clean; all referenced drawables/strings exist in all 11
  locales; decoy wiring intact (`hasDecoyBlock`, `decoyActive`,
  `decoyTargetOf`/`applyDecoyTarget`); no hardcoded yellow in Kotlin
  (one intentional WARN tag); no hardcoded English UI text; no
  instruction files in the branch diff; list index used only for the
  visual segmented shape, identity stays GUID-based.
