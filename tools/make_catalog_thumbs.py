#!/usr/bin/env python3
"""Join the rendered catalog frames into one animated WebP per exercise plus one
still per exercise, for the picking page.

Run after test/catalog_frames_test.dart.
"""
import glob, os
from PIL import Image

OUT = 'build/catalog_webp'
STILLS = 'build/catalog_stills'
os.makedirs(OUT, exist_ok=True)
os.makedirs(STILLS, exist_ok=True)
made = 0
for folder in sorted(glob.glob('build/catalog_frames/*')):
    timing = os.path.join(folder, 'duration_ms.txt')
    if not os.path.exists(timing):
        continue
    paths = sorted(glob.glob(folder + '/*.png'))
    if len(paths) < 4:
        continue
    frames = [Image.open(p).convert('RGBA') for p in paths]
    with open(timing) as fh:
        duration = int(fh.read())
    eid = os.path.basename(folder)
    frames[0].save(os.path.join(OUT, eid + '.webp'), 'WEBP',
                   save_all=True, append_images=frames[1:], duration=duration,
                   loop=0, quality=72, method=4)
    still = frames[len(frames) * 2 // 5] if len(frames) > 2 else frames[0]
    still.save(os.path.join(STILLS, eid + '.webp'), 'WEBP', quality=80, method=4)
    made += 1
print(f'catalog animations: {made}')
if not made:
    raise SystemExit('no frames found: run test/catalog_frames_test.dart first')
