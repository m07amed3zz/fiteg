#!/usr/bin/env python3
"""Re-encode the ExerciseDB demo clips from GIF to animated WebP.

Flutter plays animated WebP with the same Image widget it uses for GIF, and the
file is roughly a third of the size, which keeps the APK inside Telegram's
50 MB upload limit. `assets/seed/demo_index.json` is rewritten to the new
paths; the still frames in assets/media/edb_frames are untouched.

Usage:  python3 tools/compress_demos.py
"""
import json, os, sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
INDEX = os.path.join(ROOT, 'assets/seed/demo_index.json')


def convert(src, dst, quality=62):
    im = Image.open(src)
    frames = []
    duration = im.info.get('duration', 80)
    try:
        while True:
            frames.append(im.convert('RGBA').copy())
            im.seek(im.tell() + 1)
    except EOFError:
        pass
    if not frames:
        raise RuntimeError('no frames')
    frames[0].save(dst, 'WEBP', save_all=True, append_images=frames[1:],
                   duration=duration, loop=0, quality=quality, method=4)


def main():
    data = json.load(open(INDEX))
    exercises = data['exercises']
    before = after = converted = reused = 0
    failed = []
    for slug, path in list(exercises.items()):
        if not path.lower().endswith('.gif'):
            continue
        src = os.path.join(ROOT, path)
        dst_rel = path[:-4] + '.webp'
        dst = os.path.join(ROOT, dst_rel)
        try:
            if os.path.exists(dst) and os.path.getsize(dst) > 1000:
                reused += 1
            elif os.path.exists(src):
                convert(src, dst)
                converted += 1
                before += os.path.getsize(src)
            else:
                failed.append((slug, 'no source'))
                continue
            after += os.path.getsize(dst)
            if os.path.exists(src):
                os.remove(src)
            exercises[slug] = dst_rel
        except Exception as exc:  # noqa: BLE001 - report and keep going
            failed.append((slug, str(exc)))
    json.dump(data, open(INDEX, 'w'), ensure_ascii=False, indent=1)
    print('webp: %d converted, %d already there, %d failed' % (converted, reused, len(failed)))
    if before:
        print('gif %.1f MB -> webp %.1f MB' % (before / 1048576, after / 1048576))
    for f in failed[:5]:
        print(' FAIL', f)


if __name__ == '__main__':
    main()
