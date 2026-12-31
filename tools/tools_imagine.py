#!/usr/bin/env python3
"""Generate the exercise frames the free clip library does not cover.

The Worker (`/imagine`) turns a prompt into one image with Gemini's free tier.
Every exercise that has no clip in `assets/seed/demo_index.json` gets a frame
in the same house style: one person, plain white background, the working muscle
highlighted red, no text.

  python3 tools/tools_imagine.py --check        # is the daily quota open?
  python3 tools/tools_imagine.py --limit 12     # a small review batch
  python3 tools/tools_imagine.py --sheet 12     # contact sheet of the batch
  python3 tools/tools_imagine.py                # everything that is missing

Resumable: an exercise that already has its three frames is skipped, so a run
that stops on the quota continues where it left off.
"""
import base64, io, json, os, sys, urllib.error, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WORKER = 'https://fiteg-photo.akhbar-eg.workers.dev/imagine'
UA = 'FitEG/1.0 (personal fitness app)'
STYLE = ('full body illustration of one man performing {en}, side view, plain white background, '
         'clean thin dark outlines, the {muscle} muscle highlighted in red, no text, no logo, '
         'no watermark, fitness exercise chart style')
SHEET = '/downloads/fiteg-ai-frames.png'


def targets():
    ex = json.load(open(os.path.join(ROOT, 'assets/seed/exercises.json')))
    rows = ex['exercises'] if isinstance(ex, dict) else ex
    demo = json.load(open(os.path.join(ROOT, 'assets/seed/demo_index.json')))['exercises']
    out = []
    for r in rows:
        slug = r['slug']
        if slug in demo:
            continue
        d = os.path.join(ROOT, 'assets/art', slug)
        if all(os.path.exists(os.path.join(d, f'{i}.webp')) for i in (1, 2, 3)):
            continue
        out.append((slug, r.get('en') or slug, r.get('primary') or 'main'))
    return out


def ask(prompt, timeout=90):
    body = json.dumps({'prompt': prompt}).encode()
    req = urllib.request.Request(WORKER, data=body, headers={
        'Content-Type': 'application/json', 'User-Agent': UA})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read())


def quota_state():
    try:
        ask('a plain grey square, no text')
        return 'QUOTA AVAILABLE'
    except urllib.error.HTTPError as e:
        raw = e.read().decode('utf-8', 'replace')
        if e.code == 429 or 'quota' in raw.lower():
            return 'QUOTA: ' + raw[:200]
        return f'HTTP {e.code}: {raw[:200]}'
    except Exception as e:  # noqa: BLE001
        return f'ERROR: {e}'


def save(slug, b64):
    from PIL import Image
    d = os.path.join(ROOT, 'assets/art', slug)
    os.makedirs(d, exist_ok=True)
    im = Image.open(io.BytesIO(base64.b64decode(b64))).convert('RGB')
    im.thumbnail((320, 320))
    for i in (1, 2, 3):
        im.save(os.path.join(d, f'{i}.webp'), 'WEBP', quality=82)


def main():
    if '--check' in sys.argv:
        print(quota_state())
        return
    todo = targets()
    if '--limit' in sys.argv:
        todo = todo[:int(sys.argv[sys.argv.index('--limit') + 1])]
    if '--sheet' in sys.argv:
        make_sheet(todo[:int(sys.argv[sys.argv.index('--sheet') + 1])])
        return
    print(f'{len(todo)} exercises without art')
    done = 0
    for slug, en, muscle in todo:
        try:
            res = ask(STYLE.format(en=en, muscle=muscle))
            if 'image' not in res:
                print('STOP', slug, str(res)[:160])
                break
            save(slug, res['image'])
            done += 1
            print('ok', slug, flush=True)
        except urllib.error.HTTPError as e:
            raw = e.read().decode('utf-8', 'replace')
            print('STOP', e.code, raw[:160])
            break
        except Exception as e:  # noqa: BLE001
            print('SKIP', slug, e)
    print(f'generated {done}; {len(targets())} still missing')


def make_sheet(items):
    from PIL import Image
    if not items:
        print('nothing to sheet')
        return
    cell, cols = 240, 4
    rows = (len(items) + cols - 1) // cols
    sheet = Image.new('RGB', (cols * cell, rows * (cell + 18)), 'white')
    for i, (slug, _, _) in enumerate(items):
        p = os.path.join(ROOT, 'assets/art', slug, '1.webp')
        if not os.path.exists(p):
            continue
        im = Image.open(p).convert('RGB')
        im.thumbnail((cell, cell))
        x, y = (i % cols) * cell, (i // cols) * (cell + 18)
        sheet.paste(im, (x + (cell - im.width) // 2, y + (cell - im.height) // 2))
    sheet.save(SHEET)
    print('sheet ->', SHEET)


if __name__ == '__main__':
    main()
