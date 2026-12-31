#!/usr/bin/env python3
"""Re-download the ExerciseDB clips the app bundles, and rebuild the phase frames.

The media is not in the repo archive (it is ~20 MB of GIFs). This script reads
assets/seed/demo_index.json, which maps exercise slug -> assets/media/edb/<id>.gif,
downloads each clip once, and cuts three still frames (start/middle/end) into
assets/media/edb_frames/<id>_{1,2,3}.webp.

Usage:  python3 tools_fetch_edb_media.py
"""
import json, os, subprocess, time, urllib.request

ROOT = os.path.dirname(os.path.abspath(__file__))
INDEX = os.path.join(ROOT, 'assets/seed/demo_index.json')
CLIPS = os.path.join(ROOT, 'assets/media/edb')
FRAMES = os.path.join(ROOT, 'assets/media/edb_frames')
BASE = 'https://static.exercisedb.dev/media/{id}.gif'
UA = {'user-agent': 'FitEG-build/1.0'}


def valid(path):
    if not os.path.exists(path) or os.path.getsize(path) < 5000:
        return False
    r = subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'stream=width', '-of', 'csv=p=0', path],
                       capture_output=True)
    return r.returncode == 0 and r.stdout.strip() != b''


def main():
    os.makedirs(CLIPS, exist_ok=True)
    os.makedirs(FRAMES, exist_ok=True)
    index = json.load(open(INDEX))['exercises']
    ids = sorted({os.path.basename(p)[:-4] for p in index.values()})
    print(f'{len(ids)} clips for {len(index)} exercises')

    for i, eid in enumerate(ids, 1):
        path = os.path.join(CLIPS, f'{eid}.gif')
        for attempt in range(3):
            if valid(path):
                break
            try:
                req = urllib.request.Request(BASE.format(id=eid), headers=UA)
                with urllib.request.urlopen(req, timeout=30) as r:
                    open(path, 'wb').write(r.read())
            except Exception as e:
                print(' retry', eid, e, flush=True)
                time.sleep(2)
        if not valid(path):
            print(' FAILED', eid, flush=True)
            continue
        for idx, frame in ((1, 0), (2, 6), (3, 11)):
            out = os.path.join(FRAMES, f'{eid}_{idx}.webp')
            if os.path.exists(out):
                continue
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', path,
                            '-vf', f"select='eq(n\\,{frame})',scale=180:180:flags=lanczos",
                            '-frames:v', '1', '-quality', '80', out], check=False)
        if i % 25 == 0:
            print(f'  {i}/{len(ids)}', flush=True)
    print('done')


if __name__ == '__main__':
    main()
