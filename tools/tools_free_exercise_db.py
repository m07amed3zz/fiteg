#!/usr/bin/env python3
"""Fill exercise art from the free-exercise-db library (public domain).

Only a strict match is taken: the exercise's English name must equal the
library's name (letters and digits only) *and* the primary muscle must agree.
Anything less is skipped — a picture of a different movement is worse than the
muscle map we already show.

  python3 tools/tools_free_exercise_db.py --plan     # what would be taken
  python3 tools/tools_free_exercise_db.py            # take them
"""
import hashlib, io, json, os, re, sys, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = 'https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/'
PLACEHOLDER = '2f87852b413831ab3fcfdc82cddf3e60'
UA = 'FitEG/1.0'
# their muscle names -> the app's muscle codes
MUSCLE = {
    'chest': 'chest', 'lats': 'lats', 'middle back': 'upper_back', 'lower back': 'lower_back',
    'shoulders': 'shoulders_front', 'biceps': 'biceps', 'triceps': 'triceps',
    'abdominals': 'abs', 'quadriceps': 'quads', 'hamstrings': 'hamstrings',
    'glutes': 'glutes', 'calves': 'calves', 'forearms': 'forearms', 'traps': 'traps',
    'adductors': 'adductors', 'abductors': 'abductors', 'neck': 'traps',
}


def norm(s):
    return re.sub(r'[^a-z0-9]+', '', (s or '').lower())


def load():
    ex = json.load(open(os.path.join(ROOT, 'assets/seed/exercises.json')))
    rows = ex['exercises'] if isinstance(ex, dict) else ex
    demo = json.load(open(os.path.join(ROOT, 'assets/seed/demo_index.json')))['exercises']
    cache = os.path.join(ROOT, '.free_exercise_db.json')
    if not os.path.exists(cache):
        url = 'https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/dist/exercises.json'
        req = urllib.request.Request(url, headers={'User-Agent': UA})
        with urllib.request.urlopen(req, timeout=45) as r, open(cache, 'wb') as f:
            f.write(r.read())
    lib = json.load(open(cache))
    return rows, demo, lib


def plan():
    rows, demo, lib = load()
    by = {}
    for item in lib:
        by.setdefault(norm(item['name']), []).append(item)
    take = []
    for r in rows:
        slug = r['slug']
        if slug in demo:
            continue
        d = os.path.join(ROOT, 'assets/art', slug)
        first = os.path.join(d, '1.webp')
        # The generator writes the same grey stand-in for every uncovered
        # exercise; that file is "no art", not art.
        if os.path.exists(first) and hashlib.md5(open(first, 'rb').read()).hexdigest() != PLACEHOLDER:
            continue
        cands = by.get(norm(r.get('en')), [])
        want = r.get('primary')
        for c in cands:
            their = {MUSCLE.get(m.lower()) for m in (c.get('primaryMuscles') or [])}
            if want in their and c.get('images'):
                take.append((slug, c['name'], c['images']))
                break
    return take


def fetch(url):
    req = urllib.request.Request(BASE + url, headers={'User-Agent': UA})
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.read()


def main():
    take = plan()
    print(f'{len(take)} strict matches')
    if '--plan' in sys.argv:
        for slug, name, _ in take[:20]:
            print('  ', slug, '<-', name)
        return
    from PIL import Image
    done = 0
    for slug, name, images in take:
        try:
            imgs = [Image.open(io.BytesIO(fetch(p))).convert('RGB') for p in images[:2]]
            d = os.path.join(ROOT, 'assets/art', slug)
            os.makedirs(d, exist_ok=True)
            frames = [imgs[0], imgs[-1], imgs[0]]
            for i, im in enumerate(frames, start=1):
                im.thumbnail((320, 320))
                im.save(os.path.join(d, f'{i}.webp'), 'WEBP', quality=82)
            done += 1
            print('ok', slug, '<-', name)
        except Exception as e:  # noqa: BLE001
            print('SKIP', slug, e)
    print(f'took {done}')


if __name__ == '__main__':
    main()
