# FitEG — handoff

A Flutter Android fitness + nutrition app for Mohamed Ezz (Arabic/Egyptian, Africa/Cairo).
Package `com.fiteg.fiteg`. Last build: 1.0.0+18, 73.7 MB arm64, signed with the debug keystore.

## Build (works offline, no network needed)
```bash
export PATH="$HOME/sdk/flutter/bin:$HOME/sdk/android-sdk/cmake/3.22.1/bin:$PATH"
export JAVA_HOME="$HOME/sdk/jdk17" ANDROID_SDK_ROOT="$HOME/sdk/android-sdk" \
       ANDROID_HOME="$HOME/sdk/android-sdk" FLUTTER_ROOT="$HOME/sdk/flutter"

# 1. Dart AOT + assets
flutter assemble --no-version-check -dTargetPlatform=android-arm64 -dBuildMode=release \
  -dTargetFile=lib/main.dart -dTreeShakeIcons=true \
  --output=build/flutter_assets_release android_aot_bundle_release_android-arm64

# 2. hand the freshly built artefacts to Gradle (its own Flutter task is skipped,
#    it wants the network)
cp build/flutter_assets_release/arm64-v8a/app.so build/app/intermediates/flutter/release/arm64-v8a/app.so
rm -rf build/app/intermediates/flutter/release/flutter_assets
cp -r build/flutter_assets_release/flutter_assets build/app/intermediates/flutter/release/flutter_assets

# 3. APK (lint off: image_picker_android's lint crashes on JDK17)
cd android && ./gradlew :app:assembleRelease -x :app:compileFlutterBuildRelease \
  -x lintVitalAnalyzeRelease -x lintVitalReportRelease -x lintVitalRelease \
  -Pandroid.injected.build.abi=arm64-v8a

# 4. sign
BT=$HOME/sdk/android-sdk/build-tools/36.0.0
cp ../build/app/outputs/flutter-apk/app-release.apk /tmp/raw.apk
$BT/zipalign -f -p 4 /tmp/raw.apk /tmp/aligned.apk
$BT/apksigner sign --ks ~/.android/debug.keystore --ks-pass pass:android \
  --key-pass pass:android --out /downloads/fiteg/FitEG-1.0.0-arm64.apk /tmp/aligned.apk
```
`android/local.properties` holds `flutter.versionCode` — bump it there, the Gradle task is skipped.

## Media that is not in this archive
`assets/media/` (ExerciseDB clips + phase frames) is excluded: run `python3 tools_fetch_edb_media.py`
to re-download it from `assets/seed/demo_index.json`. Same for `assets/art/`, `assets/covers/`,
`assets/repdb/` (they were in earlier build outputs).

## Worker (photo calories + translation + image generation)
`worker/fiteg-photo.js` is deployed to https://fiteg-photo.akhbar-eg.workers.dev
Routes: `POST /analyze` (photo -> dishes), `POST /translate` (100 names -> Arabic),
`POST /imagine` (prompt -> image). Secret `GEMINI_API_KEY` lives on the Worker.
Deploy without wrangler: PUT the script with the Cloudflare API token from the vault
(`tools vault write-file --name "Cloudflare API token — Veloai deploy"`), account id
`b1f0f590c672aabc810e607dd70aee7d`.

## Data
- `assets/seed/exercises.json` — 381 exercises, Arabic + English, steps/breathing/mistakes/tips.
- `assets/seed/foods.json` — 7,003 foods; 6,305 Arabic names translated by Gemini
  (`tools_translate_foods.py`, cache `.food_ar_cache.json`); 37 duplicates marked `merged_into`
  (the importer skips them, nothing is deleted from the file).
- `assets/seed/demo_index.json` — slug -> bundled clip; 257 of 381 have media.
- `assets/seed/injuries.json` — 14 injuries, curated "suitable" (10-15) + "avoid" lists.
- `assets/seed/core.json` — core stability / movement sets, no loaded flexion, no heavy axial load (L5-S1).
- `_seedVersion` in `lib/core/db/app_database.dart` — bump it when seeds change.

## What is left
1. **124 exercises without a clip.** `/imagine` works but Gemini's image quota was exhausted
   (429, resets ~10:00 Cairo). Generate 3 frames per exercise, review each by eye, cache on disk.
2. **APK size** — 73.7 MB today. Biggest: libs for 3 ABIs (20 MB of x86_64 + armeabi-v7a that are
   not needed), covers 9.1 MB of PNG, GIFs 17 MB. Stripping the other ABIs alone lands ~53 MB.
3. Food icons: 5,098 of 7,003 get a specific emoji (72.8%); the rest fall back to the category emoji.
4. Nothing is committed to git yet, and there is no remote.
