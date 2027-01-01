# FitEG

An offline-first Android fitness and nutrition app built with Flutter: an
exercise library with live 3D playback, ready-made training programs, session
logging, food and macro tracking, progress charts, and Arabic/English UI with
RTL and light/dark themes.

The app is Arabic-first (Egyptian Arabic copy, Arabic numerals option) and works
without a network connection once installed.

## What is in the app

- **Exercise library** — 118 exercises, each with a live 3D animation rendered
  on the device (no video files), muscle highlighting, movement phases, how-to
  steps, mistakes to avoid and the muscles worked.
- **Sections** — the library is browsable by muscle group, equipment, difficulty
  and favourites, plus a body map and an injury screen that splits movements
  into "suitable" and "avoid".
- **Programs** — twelve structured programs (PPL, Upper/Lower, 5/3/1, GVT, PHUL,
  PHAT, Starting Strength, Texas method and more) with day templates and
  progression rules.
- **Sessions** — run a workout from a program or from scratch, log sets, reps and
  weight, and see history per exercise.
- **Nutrition** — a food database with macros, a daily log, water tracking and
  targets derived from the onboarding answers.
- **Progress** — body measurements, weight trend and training volume charts.
- **Onboarding** — a questionnaire that sets the profile, goals, injuries and
  available equipment the rest of the app reads.

## Repository layout

```
lib/                 app code (features/, core/, l10n/)
assets/seed/         JSON the app seeds its database from
assets/e3d/          the 3D exercise dataset, fetched at build time (see below)
assets/media/        stills and phase frames rendered from the 3D clips
supabase/            SQL schema and migrations for the optional backend
worker/              Cloudflare Worker that proxies photo recognition
tools/               build-time asset pipeline (Python)
test/                widget, golden and data tests
```

## Build

Requirements: Flutter 3.50.4 (stable), JDK 17, Android SDK with the arm64
platform tools.

```bash
flutter pub get
flutter build apk --release --target-platform android-arm64
```

The APK lands in `build/app/outputs/flutter-apk/app-release.apk`.

Some assets are generated and not committed:

```bash
python3 -m pip install pillow
python3 tools_assets.py              # covers, backdrops, food tiles, muscle map
```

Exercise pictures come only from the 3D dataset. After fetching it, render the
stills with `flutter test test/e3d_frames_test.dart`.

The 3D dataset is fetched from its own repository, one sex variant at a time:

```bash
dart run exercise_player_3d:dataset fetch \
  --exercises "$(cat data/e3d_ids.txt)" --sex male --out assets/e3d
```

`data/e3d_ids.txt` and `data/e3d_map.json` are the curated mapping from the
app's exercise slugs to the ids inside that dataset: same movement, same
equipment, same body position. Only the mapped exercises appear in the library.

`.github/workflows/build.yml` runs all of the above on GitHub Actions and
uploads the APK plus the screenshots it captures.

## Signing

No key material is in this repository. To sign release builds with your own key,
create `android/key.properties` (git-ignored):

```
storeFile=../keystore/release.keystore
storePassword=...
keyAlias=...
keyPassword=...
```

Without that file the release build falls back to the standard Android debug
key, which is fine for installing on your own device but not for distribution.

## Backend (optional)

The app runs fully offline; the backend pieces are optional.

- `supabase/` — schema and migrations for syncing sessions and profiles.
- `worker/` — a Cloudflare Worker that turns a food photo into a recognition
  result. It reads the Gemini key from a Worker secret:
  `npx wrangler secret put GEMINI_API_KEY`. The key is never in the app or the
  repository.

## Third-party assets and licences

The in-app **Art credits** screen carries the full notices. In short:

- Live 3D exercise playback: [`exercise_player_3d`](https://pub.dev/packages/exercise_player_3d) (MIT) with the
  [`exercise_player_3d_data`](https://github.com/lerpof/exercise_player_3d_data) dataset (MIT, © Mustafa Cihat Aykaş);
  some equipment meshes come from `gym3d` (MIT, © devteamdrew).
- Exercise illustrations: Workout Guide by Bryl Lim / Everkinetic (CC BY-SA 4.0).
- Muscle map outlines: react-body-highlighter (MIT).
- Exercise clips and stills: ExerciseDB OSS set and the free RepDB pack
  (CC BY-NC 4.0), used unchanged for personal, non-commercial use.

Check those licences before using the assets commercially.
