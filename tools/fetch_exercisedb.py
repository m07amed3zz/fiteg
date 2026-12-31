#!/usr/bin/env python3
"""Download the whole ExerciseDB OSS catalogue once, slowly, into data/.

The API throttles hard: it answers 429 if pages come back to back and its
cursor can repeat a page when that happens, so the fetch keeps a set of ids it
has already seen and only trusts `nextCursor` when the page actually added
something new. Progress is saved after every page, so a run that stops can be
resumed by running it again.

  python3 tools/fetch_exercisedb.py            # up to 12 pages this run
  python3 tools/fetch_exercisedb.py --pages 20
"""
import json, os, sys, time, urllib.error, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'data/exercisedb_catalogue.json')
STATE = os.path.join(ROOT, 'data/.exercisedb_state.json')
API = 'https://oss.exercisedb.dev/api/v1/exercises'
UA = 'FitEG/1.0 (personal project)'
PAUSE = 10


def load():
    if os.path.exists(STATE):
        st = json.load(open(STATE))
        return st['by_id'], st.get('cursor'), st.get('pages', 0)
    return {}, None, 0


def save(by_id, cursor, pages):
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    rows = list(by_id.values())
    json.dump(rows, open(OUT, 'w'), ensure_ascii=False)
    json.dump({'by_id': by_id, 'cursor': cursor, 'pages': pages}, open(STATE, 'w'))


def fetch(cursor):
    url = f'{API}?limit=100' + (f'&cursor={cursor}' if cursor else '')
    for attempt in range(5):
        try:
            req = urllib.request.Request(url, headers={'User-Agent': UA})
            return json.loads(urllib.request.urlopen(req, timeout=45).read())
        except urllib.error.HTTPError as e:
            if e.code == 429:
                time.sleep(PAUSE * (attempt + 1))
                continue
            raise
    return None


def main():
    limit = int(sys.argv[sys.argv.index('--pages') + 1]) if '--pages' in sys.argv else 12
    by_id, cursor, pages = load()
    print(f'resume: {len(by_id)} exercises, page {pages}')
    for _ in range(limit):
        d = fetch(cursor)
        if not d:
            print('throttled — stopping, run again later')
            break
        before = len(by_id)
        for r in d['data']:
            by_id[r['exerciseId']] = r
        added = len(by_id) - before
        pages += 1
        new_cursor = d['meta'].get('nextCursor')
        if added == 0:
            print('page repeated (no new ids) — backing off')
            time.sleep(PAUSE * 2)
            if new_cursor == cursor:
                break
        cursor = new_cursor
        save(by_id, cursor, pages)
        print(f'page {pages}: +{added} -> {len(by_id)}')
        if not d['meta'].get('hasNextPage') or not cursor:
            print('done')
            break
        time.sleep(PAUSE)


if __name__ == '__main__':
    main()
