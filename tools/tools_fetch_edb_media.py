#!/usr/bin/env python3
"""Re-download the ExerciseDB demo clips the archive does not ship.

`assets/seed/demo_index.json` maps a slug to the bundled clip path
(`assets/media/edb/<id>.gif`); the file itself lives on the public CDN at
`https://static.exercisedb.dev/media/<id>.gif`.

Resumable: a clip that already exists on disk is skipped, so a run that the
shell cuts short simply continues next time.

  python3 tools/tools_fetch_edb_media.py [--limit N]
"""
import json, os, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
INDEX = os.path.join(ROOT, 'assets/seed/demo_index.json')
BASE = 'https://static.exercisedb.dev/media/'
UA = 'Mozilla/5.0 (X11; Linux x86_64) FitEG/1.0'


def targets():
    data = json.load(open(INDEX))
    out = []
    for slug, path in data['exercises'].items():
        dest = os.path.join(ROOT, path)
        if os.path.exists(dest) and os.path.getsize(dest) > 1000:
            continue
        out.append((slug, path.split('/')[-1], dest))
    return out


def fetch(item):
    slug, name, dest = item
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    req = urllib.request.Request(BASE + name, headers={'User-Agent': UA})
    try:
        with urllib.request.urlopen(req, timeout=25) as r, open(dest, 'wb') as f:
            f.write(r.read())
        return slug, True, None
    except Exception as e:  # noqa: BLE001 - report and keep going
        return slug, False, str(e)


def main():
    limit = None
    if '--limit' in sys.argv:
        limit = int(sys.argv[sys.argv.index('--limit') + 1])
    todo = targets()
    if limit:
        todo = todo[:limit]
    print(f'{len(todo)} clips to fetch')
    ok = bad = 0
    with ThreadPoolExecutor(max_workers=8) as pool:
        for slug, good, err in pool.map(fetch, todo):
            if good:
                ok += 1
            else:
                bad += 1
                print('FAIL', slug, err)
    print(f'done: {ok} fetched, {bad} failed, {len(targets())} still missing')


if __name__ == '__main__':
    main()
