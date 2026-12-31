#!/usr/bin/env python3
"""Put a replacement exercise picture in the app, by the number Mohamed reviewed.

The number is the one in `data/image_index.csv` (1–381, the order of
`assets/seed/exercises.json`). Nothing else identifies an exercise: numbers are
what come back from the review, so the number is the key here.

  python3 tools/apply_image_replacement.py --dry-run --num 74 --file /downloads/new.gif
  python3 tools/apply_image_replacement.py --num 74 --file /downloads/new.gif
  python3 tools/apply_image_replacement.py --list 70-80      # what those numbers are

What it does
  * the exercise already has a clip -> the old file is copied to
    `data/image_backup/<file>` and the new picture takes its exact place, so
    nothing in `demo_index.json` has to change;
  * the exercise has no clip yet ("ناقصة") -> the picture is written to
    `assets/media/edb/<slug>.gif` and a new entry is added to
    `assets/seed/demo_index.json`, which is what makes the app show it;
  * a PNG or JPEG replacement is converted to GIF, because the app plays these
    as GIFs.

Every applied change is appended to `data/image_replacements.csv` with the
number, slug, old file and new file, so a bad swap can be undone by number.
"""
import argparse, csv, json, os, shutil, sys, time
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
INDEX = os.path.join(ROOT, 'data/image_index.csv')
DEMO = os.path.join(ROOT, 'assets/seed/demo_index.json')
BACKUP = os.path.join(ROOT, 'data/image_backup')
LOG = os.path.join(ROOT, 'data/image_replacements.csv')
OK_EXT = {'.gif', '.webp', '.png', '.jpg', '.jpeg'}


def read_index():
    with open(INDEX, encoding='utf-8-sig') as f:
        return {int(r['رقم']): r for r in csv.DictReader(f)}


def load_demo():
    with open(DEMO, encoding='utf-8') as f:
        return json.load(f)


def to_gif(src, dst):
    """Copy a picture to `dst` as a GIF the app can play."""
    ext = os.path.splitext(src)[1].lower()
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    if ext == '.gif':
        shutil.copyfile(src, dst)
        return
    im = Image.open(src)
    im.seek(0)
    im.convert('RGBA').save(dst, 'GIF', save_all=False)


def apply(num, src, dry=False):
    idx = read_index()
    if num not in idx:
        raise SystemExit(f'رقم {num} مش موجود في الفهرس (١–٣٨١)')
    row = idx[num]
    slug = row['slug']
    if not os.path.exists(src):
        raise SystemExit(f'مفيش ملف بالمسار: {src}')
    if os.path.splitext(src)[1].lower() not in OK_EXT:
        raise SystemExit(f'صيغة مش مدعومة: {src}')

    demo = load_demo()
    clips = demo['exercises']
    current = clips.get(slug)
    if current:
        dst = os.path.join(ROOT, current)
        action = 'replace'
    else:
        dst = os.path.join(ROOT, 'assets/media/edb', f'{slug}.gif')
        action = 'add'
        clips[slug] = f'assets/media/edb/{slug}.gif'

    print(f'#{num}  {row["الاسم العربي"]}  ({slug})')
    print(f'   الحالة: {row["الحالة"]}  →  {action}')
    print(f'   من: {src}')
    print(f'   إلى: {os.path.relpath(dst, ROOT)}')
    if dry:
        print('   (dry run — مفيش أي تغيير اتحفظ)')
        return

    if action == 'replace' and os.path.exists(dst):
        os.makedirs(BACKUP, exist_ok=True)
        shutil.copyfile(dst, os.path.join(BACKUP, os.path.basename(dst)))

    to_gif(src, dst)
    if action == 'add':
        with open(DEMO, 'w', encoding='utf-8') as f:
            json.dump(demo, f, ensure_ascii=False, indent=1)

    new_row = not os.path.exists(LOG)
    with open(LOG, 'a', newline='', encoding='utf-8') as f:
        w = csv.writer(f)
        if new_row:
            w.writerow(['num', 'slug', 'action', 'file', 'source', 'at'])
        w.writerow([num, slug, action, os.path.relpath(dst, ROOT), src,
                    time.strftime('%Y-%m-%d %H:%M:%S')])
    print('   ✅ اتحفظ')


def show(spec):
    idx = read_index()
    if '-' in spec:
        a, b = spec.split('-')
        nums = range(int(a), int(b) + 1)
    else:
        nums = [int(spec)]
    for n in nums:
        r = idx.get(n)
        if r:
            print(f'{n:>3}  {r["الاسم العربي"]:<28} {r["slug"]:<32} {r["الحالة"]}')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--num', type=int, action='append', default=[])
    ap.add_argument('--file', action='append', default=[])
    ap.add_argument('--dry-run', action='store_true')
    ap.add_argument('--list')
    a = ap.parse_args()
    if a.list:
        show(a.list)
        return
    if not a.num or not a.file:
        raise SystemExit('محتاج --num و--file (أو --list 70-80)')
    if len(a.num) != len(a.file):
        raise SystemExit('كل رقم محتاج ملف: --num 74 --num 90 --file a.gif --file b.gif')
    for n, f in zip(a.num, a.file):
        apply(n, f, dry=a.dry_run)


if __name__ == '__main__':
    main()
