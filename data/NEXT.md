# Next steps (updated 31 Dec 11:56)

## 1. Back-view muscle map  [in progress]
`tools_assets.py :: build_muscle_map()` draws ONE front body (`_body()`) plus 10 overlays
(pectoralis, deltoids, biceps, abdominals, rectus femoris x L/R).
Need: a back body + overlays for trapezius, lats, glutes, hamstrings, calves.
`manifest.json` must say which view each muscle belongs to, and `MuscleThumb`
(`lib/widgets/repdb.dart`) must pick the right base image.
Coordinates are in a 1000x3400-ish space; copy the front geometry and mirror the y bands.

## 2. Remaining checklist screenshots
- (2) program screen rows + dose line, (3) exercise row layout, (8) switch colours dark theme,
  (9) library header heart + red card heart.
Take them after the widget tree settles (`tester.pumpAndSettle` + `precacheImage`).

## 3. APK
Blocked: box has 2 GB RAM / no swap; every gradle build OOMs it.
Waiting on parent for the GitHub repo + token -> `.github/workflows/build.yml` (already in repo)
builds a release arm64 APK and refuses `android:testOnly`.

## 4. Images
Gemini free quota 429 on all 3 image models until tomorrow 10:00. Do not retry before then.
free-exercise-db / wger images are photographs, not line art -> rejected (clash).
124 exercises currently show the cropped muscle map.

## Build rules (hard-won)
- never pass `-Pandroid.injected.*` to gradle (stamps testOnly)
- `--no-daemon --max-workers=1 -Xmx1024m --split-per-abi --target-platform android-arm64`
- `free -m` and `df -h` before any build; commit + `bash /workspace/backup.sh` after each group
- pubspec needs one `assets/art/<slug>/` line per directory

## Accounts (do not mix up)
Build repo: github.com/m07amed3zz/fiteg (private) — used only for CI builds.
Mohamed's main GitHub account is InlitX (github.com/InlitX). The browser is signed in as m07amed3zz; that is why the repo landed there. Do not switch accounts without asking him.
