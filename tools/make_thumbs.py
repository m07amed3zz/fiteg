#!/usr/bin/env python3
"""Write the stills the app shows, and nothing that moves.

Two kinds of picture come out of the 3D clips:

  * one still per exercise for the library rows, the program days and the cards,
    written to `assets/media/e3d_stills`;
  * three stills per exercise for the phase cards on the exercise screen,
    rendered by `test/e3d_frames_test.dart` and converted here from PNG to WebP
    so the bundle does not carry tens of megabytes of PNG.

The app ships no animated thumbnail and no video: the movement is the 3D model
playing on the exercise screen, and everywhere else an exercise is one still.

Run after test/e3d_frames_test.dart.
"""
import glob
import os

from PIL import Image

STILLS = 'assets/media/e3d_stills'
FRAMES = 'assets/media/e3d_frames'
os.makedirs(STILLS, exist_ok=True)

made = 0
for folder in sorted(glob.glob('build/thumb_frames/*')):
    timing = os.path.join(folder, 'duration_ms.txt')
    if not os.path.exists(timing):
        continue
    frames = sorted(glob.glob(folder + '/*.png'))
    if not frames:
        continue
    # One frame, not a sequence: a mid-rep frame reads as the movement (the
    # first frame is often the relaxed start pose), and a single picture costs
    # nothing while a list scrolls.
    still = Image.open(frames[len(frames) * 2 // 5] if len(frames) > 2 else frames[0]).convert('RGBA')
    still.save(os.path.join(STILLS, os.path.basename(folder) + '.webp'), 'WEBP', quality=80, method=4)
    made += 1

print(f'exercise stills: {made}')
if not made:
    raise SystemExit('no frames found: run test/e3d_frames_test.dart first')

# The phase cards: same pictures, a fraction of the weight.
converted = 0
for path in sorted(glob.glob(os.path.join(FRAMES, '*.png'))):
    out = path[:-4] + '.webp'
    Image.open(path).convert('RGBA').save(out, 'WEBP', quality=82, method=4)
    os.remove(path)
    converted += 1
print(f'phase stills converted to webp: {converted}')
