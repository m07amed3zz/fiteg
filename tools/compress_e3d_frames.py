#!/usr/bin/env python3
"""Shrink the rendered 3D stills before they are packed into the APK.

The renderer writes PNG; the frames are shown at 62-74 px on a phone, so a
320 px WebP is indistinguishable and roughly a tenth of the weight. The APK
went from 50 MB to 116 MB on PNG alone, which is why this step exists.

Usage:  python3 tools/compress_e3d_frames.py
"""
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIRS = [os.path.join(ROOT, 'assets/media/e3d_frames'), os.path.join(ROOT, 'assets/media/e3d_thumbs')]


def main():
    converted = kept = 0
    before = after = 0
    for d in DIRS:
        if not os.path.isdir(d):
            continue
        for name in sorted(os.listdir(d)):
            if not name.endswith('.png'):
                continue
            src = os.path.join(d, name)
            dst = src[:-4] + '.webp'
            before += os.path.getsize(src)
            with Image.open(src) as im:
                im.convert('RGB').save(dst, 'WEBP', quality=80, method=6)
            after += os.path.getsize(dst)
            os.remove(src)
            converted += 1
    print('e3d stills: %d converted, %d kept, %.1f MB -> %.1f MB'
          % (converted, kept, before / 1e6, after / 1e6))


if __name__ == '__main__':
    main()
