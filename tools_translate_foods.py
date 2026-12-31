#!/usr/bin/env python3
"""Translate the food table through the FitEG Worker (Gemini), with a cache.

Usage:
  python3 tools_translate_foods.py --worker https://fiteg-photo.akhbar-eg.workers.dev [--limit 200] [--dry]

- Only foods whose Arabic is missing or identical to the English are sent.
- Every answer is cached in /tmp/food_ar_cache.json, so a re-run costs nothing.
- Nothing is deleted: a row keeps its slug and macros, only `nameAr` changes.
- Prints a review sample; --write saves assets/seed/foods.json.
"""
import argparse, json, os, random, sys, time, urllib.request

ROOT = os.path.dirname(os.path.abspath(__file__))
FOODS = os.path.join(ROOT, 'assets/seed/foods.json')
CACHE = os.path.join(ROOT, '.food_ar_cache.json')
BATCH = 100

def has_arabic(s):
    return any('\u0600' <= ch <= '\u06ff' for ch in s or '')

def call(worker, names):
    body = json.dumps({'names': names}).encode()
    req = urllib.request.Request(worker.rstrip('/') + '/translate', data=body,
                                 headers={'content-type': 'application/json',
                                          'user-agent': 'FitEG-build/1.0'})
    with urllib.request.urlopen(req, timeout=90) as r:
        return json.loads(r.read().decode())

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--worker', required=True)
    ap.add_argument('--limit', type=int, default=0)
    ap.add_argument('--write', action='store_true')
    ap.add_argument('--review', type=int, default=40)
    args = ap.parse_args()

    data = json.load(open(FOODS))
    foods = data['foods'] if isinstance(data, dict) and 'foods' in data else data
    cache = json.load(open(CACHE)) if os.path.exists(CACHE) else {}

    todo = []
    for f in foods:
        en = f.get('en') or ''
        ar = f.get('ar') or ''
        if not en or (has_arabic(ar) and ar.strip() != en.strip()):
            continue
        if en in cache:
            continue
        todo.append(en)
    todo = list(dict.fromkeys(todo))
    if args.limit:
        todo = todo[:args.limit]
    print(f'{len(todo)} names need Arabic, {len(cache)} already cached', flush=True)

    for i in range(0, len(todo), BATCH):
        chunk = todo[i:i + BATCH]
        for attempt in range(3):
            try:
                out = call(args.worker, chunk)
                break
            except Exception as e:
                print('retry', attempt, e, flush=True)
                time.sleep(5 * (attempt + 1))
        else:
            print('gave up on batch', i, flush=True)
            continue
        got = {it['en']: it['ar'] for it in out.get('items', [])}
        for en in chunk:
            if en in got and has_arabic(got[en]):
                cache[en] = got[en]
        json.dump(cache, open(CACHE, 'w'), ensure_ascii=False)
        print(f'batch {i//BATCH + 1}: {len(got)}/{len(chunk)} answered, cache {len(cache)}', flush=True)
        time.sleep(1.5)

    sample = random.sample(sorted(cache.items()), min(args.review, len(cache)))
    print('\n--- review sample ---')
    for en, ar in sample:
        print(f'{en[:60]:60s} -> {ar}')

    if args.write:
        changed = 0
        for f in foods:
            en = f.get('en') or ''
            if en in cache and cache[en] != f.get('ar'):
                f['ar'] = cache[en]
                changed += 1
        json.dump(data, open(FOODS, 'w'), ensure_ascii=False, indent=1)
        print(f'\nwrote {changed} Arabic names into {FOODS}')

if __name__ == '__main__':
    main()
