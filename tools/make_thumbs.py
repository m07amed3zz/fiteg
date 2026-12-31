#!/usr/bin/env python3
"""Join the rendered frames into one animated WebP per exercise.

Run after test/e3d_frames_test.dart.
"""
import glob, os
from PIL import Image

OUT = 'assets/media/e3d_thumbs'
os.makedirs(OUT, exist_ok=True)
made = 0
for folder in sorted(glob.glob('build/thumb_frames/*')):
    timing = os.path.join(folder, 'duration_ms.txt')
    if not os.path.exists(timing):
        continue
    frames = [Image.open(p).convert('RGBA') for p in sorted(glob.glob(folder + '/*.png'))]
    with open(timing) as fh:
        duration = int(fh.read())
    frames[0].save(os.path.join(OUT, os.path.basename(folder) + '.webp'), 'WEBP',
                   save_all=True, append_images=frames[1:], duration=duration,
                   loop=0, quality=75, method=4)
    made += 1
print(f'animated thumbnails: {made}')
if not made:
    raise SystemExit('no frames found: run test/e3d_frames_test.dart first')
