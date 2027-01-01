#!/usr/bin/env python3
"""Join the rendered frames into one animated WebP per exercise, and write one
still per exercise for the library grid.

Run after test/e3d_frames_test.dart.
"""
import glob, os
from PIL import Image

OUT = 'assets/media/e3d_thumbs'
STILLS = 'assets/media/e3d_stills'
os.makedirs(OUT, exist_ok=True)
os.makedirs(STILLS, exist_ok=True)
made = 0
for folder in sorted(glob.glob('build/thumb_frames/*')):
    timing = os.path.join(folder, 'duration_ms.txt')
    if not os.path.exists(timing):
        continue
    frames = [Image.open(p).convert('RGBA') for p in sorted(glob.glob(folder + '/*.png'))]
    with open(timing) as fh:
        duration = int(fh.read())
    slug = os.path.basename(folder)
    frames[0].save(os.path.join(OUT, slug + '.webp'), 'WEBP',
                   save_all=True, append_images=frames[1:], duration=duration,
                   loop=0, quality=75, method=4)
    # The library row shows one still, not a sequence: a mid-rep frame reads as
    # the movement (the first frame is often the relaxed start pose), and a
    # single frame decodes once and costs nothing while the list scrolls.
    still = frames[len(frames) * 2 // 5] if len(frames) > 2 else frames[0]
    still.save(os.path.join(STILLS, slug + '.webp'), 'WEBP', quality=80, method=4)
    made += 1
print(f'animated thumbnails: {made}')
if not made:
    raise SystemExit('no frames found: run test/e3d_frames_test.dart first')
