#!/usr/bin/env python3
"""Cut three still frames (start / middle / end) out of every ExerciseDB clip.

The app shows them as the phase cards on the exercise detail screen:
`assets/media/edb_frames/<id>_1.webp` (start), `_2.webp` (middle), `_3.webp` (end).

Uses Pillow, which the build already installs, so it needs no ffmpeg.

Usage:  python3 tools/make_edb_frames.py
"""
import json, os, sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
INDEX = os.path.join(ROOT, 'assets/seed/demo_index.json')
CLIPS = os.path.join(ROOT, 'assets/media/edb')
OUT = os.path.join(ROOT, 'assets/media/edb_frames')


def main():
    os.makedirs(OUT, exist_ok=True)
    data = json.load(open(INDEX))['exercises']
    ids = sorted({os.path.splitext(os.path.basename(p))[0] for p in data.values()})
    made = skipped = missing = failed = 0
    for eid in ids:
        clip = None
        for ext in ('.gif', '.webp'):
            cand = os.path.join(CLIPS, eid + ext)
            if os.path.exists(cand):
                clip = cand
                break
        if clip is None:
            clip = os.path.join(CLIPS, eid + '.gif')
        targets = [os.path.join(OUT, '%s_%d.webp' % (eid, i)) for i in (1, 2, 3)]
        if all(os.path.exists(t) and os.path.getsize(t) > 500 for t in targets):
            skipped += 1
            continue
        if not os.path.exists(clip) or os.path.getsize(clip) < 1000:
            missing += 1
            continue
        try:
            with Image.open(clip) as im:
                n = getattr(im, 'n_frames', 1)
                picks = (0, n // 2, max(n - 1, 0))
                for idx, frame_no in enumerate(picks, 1):
                    im.seek(frame_no)
                    frame = im.convert('RGB')
                    frame.save(targets[idx - 1], 'WEBP', quality=82, method=4)
            made += 1
        except Exception as exc:  # noqa: BLE001 - report and keep going
            failed += 1
            print('FAIL', eid, exc)
    print('frames: %d clips cut, %d already there, %d without a clip, %d failed'
          % (made, skipped, missing, failed))
    if made == 0 and skipped == 0:
        print('::error::no frames were produced')
        sys.exit(1)


if __name__ == '__main__':
    main()
