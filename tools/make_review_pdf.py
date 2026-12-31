#!/usr/bin/env python3
"""A review book: one row per exercise, its picture, and its muscle map.

Every picture is checked against its exercise by hand, so the page has to carry
both at once: the number he quotes back, the Arabic name, the picture the app
shows, and the anatomical map with the primary muscle in orange and the helpers
in turquoise. Rows are 4 to a page so they stay readable on a phone.

  python3 tools/make_review_pdf.py            # -> /downloads/fiteg-review.pdf
  python3 tools/make_review_pdf.py --png      # page images instead
"""
import csv, io, json, os, re, sys
from PIL import Image, ImageDraw, ImageFont


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PATHS = os.path.join(ROOT, 'lib/features/exercises/body_paths.dart')
AR_B = os.path.join(ROOT, 'assets/fonts/NotoSansArabic-Bold.ttf')
AR_R = os.path.join(ROOT, 'assets/fonts/NotoSansArabic-Regular.ttf')
ORANGE, TURQ, GREY, INK, PAPER = (255, 122, 26), (38, 198, 218), (198, 193, 184), (26, 27, 31), (250, 248, 244)
ALIASES = {'lats': 'upper_back', 'shoulders_side': 'shoulders_front', 'adductors': 'abductors'}
NON_MUSCLE = {'cardio', 'mobility'}
PAGE = (1240, 1754)          # A4 at 150 dpi
ROWS_PER_PAGE = 4


LAT_B = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
LAT_R = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'


def ar_text(d, xy, text, font, fill, anchor='ra'):
    """Arabic as Arabic: raqm shapes and orders it, so the string goes in raw."""
    d.text(xy, text or '', font=font, fill=fill, anchor=anchor, direction='rtl', language='ar')


def lat_text(d, xy, text, font, fill, anchor='la'):
    d.text(xy, text or '', font=font, fill=fill, anchor=anchor)


def parse_paths():
    src = open(PATHS, encoding='utf-8').read()
    out = {}
    for view, name in (('front', 'kAnteriorMuscles'), ('back', 'kPosteriorMuscles')):
        block = src.split(name, 1)[1].split('\n};', 1)[0]
        muscles = {}
        for code, body in re.findall(r"'([a-z_]+)':\s*\[(.*?)\n  \],", block, re.S):
            polys = []
            for poly in re.findall(r"\[(Offset\([^\]]+)\)\]", body):
                pts = [(float(a), float(b)) for a, b in re.findall(r"Offset\(([\d.]+),\s*([\d.]+)\)", poly)]
                if len(pts) > 2:
                    polys.append(pts)
            if polys:
                muscles[code] = polys
        out[view] = muscles
    return out


PATHS_BY_VIEW = parse_paths()


def body_map(primary, secondary, w, h):
    """Both figures, side by side, coloured like the app."""
    img = Image.new('RGB', (w, h), PAPER)
    d = ImageDraw.Draw(img)
    pri = ALIASES.get(primary, primary)
    sec = {ALIASES.get(s, s) for s in secondary}
    for i, view in enumerate(('front', 'back')):
        muscles = PATHS_BY_VIEW[view]
        ox = i * (w // 2)
        box_w, box_h = w // 2 - 8, h - 6
        scale = min(box_w / 100.0, box_h / 200.0) * 0.92
        offx = ox + (box_w - 100 * scale) / 2
        offy = 3 + (box_h - 200 * scale) / 2
        for code, polys in muscles.items():
            fill = ORANGE if code == pri else (TURQ if code in sec else GREY)
            for pts in polys:
                d.polygon([(offx + x * scale, offy + y * scale) for x, y in pts], fill=fill,
                          outline=(90, 88, 84))
    return img


def picture(row, size):
    """What the app shows for this exercise, or a clear «ناقصة» plate."""
    idx = row['_clip']
    if idx and os.path.exists(os.path.join(ROOT, idx)):
        im = Image.open(os.path.join(ROOT, idx))
        im.seek(0)
        im = im.convert('RGB')
    else:
        return None
    im.thumbnail((size, size))
    plate = Image.new('RGB', (size, size), (255, 255, 255))
    plate.paste(im, ((size - im.width) // 2, (size - im.height) // 2))
    return plate


def main():
    rows = list(csv.DictReader(open(os.path.join(ROOT, 'data/image_index.csv'), encoding='utf-8-sig')))
    ex = {r['slug']: r for r in json.load(open(os.path.join(ROOT, 'assets/seed/exercises.json')))['exercises']}
    demo = json.load(open(os.path.join(ROOT, 'assets/seed/demo_index.json')))['exercises']
    for row in rows:
        e = ex.get(row['slug'], {})
        row['_primary'] = e.get('primary', '')
        row['_secondary'] = e.get('secondary') or []
        row['_clip'] = demo.get(row['slug'])

    f_num = ImageFont.truetype(AR_B, 40)
    f_ar = ImageFont.truetype(AR_B, 34)
    f_en = ImageFont.truetype(LAT_R, 22)
    f_en_b = ImageFont.truetype(LAT_B, 24)
    f_lbl = ImageFont.truetype(AR_R, 24)

    def wrap(text, font, width, max_lines=2):
        """Break a line on spaces so it never leaves its column."""
        words = (text or '').split()
        lines, cur = [], ''
        for w in words:
            trial = (cur + ' ' + w).strip()
            if font.getlength(trial) <= width:
                cur = trial
            else:
                if cur:
                    lines.append(cur)
                cur = w
                if len(lines) == max_lines:
                    break
        if cur and len(lines) < max_lines:
            lines.append(cur)
        if not lines:
            return ['']
        if len(lines) == max_lines and font.getlength(' '.join(words)) > sum(font.getlength(l) for l in lines):
            last = lines[-1]
            while font.getlength(last + '…') > width and len(last) > 2:
                last = last[:-1]
            lines[-1] = last.rstrip(' -,') + '…'
        return lines

    pages = []
    for start_i in range(0, len(rows), ROWS_PER_PAGE):
        chunk = rows[start_i:start_i + ROWS_PER_PAGE]
        page = Image.new('RGB', PAGE, PAPER)
        d = ImageDraw.Draw(page)
        ar_text(d, (PAGE[0] - 40, 30), f"مراجعة صور التمارين، صفحة {len(pages) + 1}", f_num, INK)
        lat_text(d, (40, 42), f"{chunk[0]['رقم']}–{chunk[-1]['رقم']}", f_en, (120, 116, 110))
        top = 110
        row_h = (PAGE[1] - 140) // ROWS_PER_PAGE
        for k, row in enumerate(chunk):
            y = top + k * row_h
            d.rectangle([30, y + 6, PAGE[0] - 30, y + row_h - 10], outline=(222, 216, 206))
            size = row_h - 60
            # picture column
            px, py = 56, y + 30
            pic = picture(row, size)
            if pic is None:
                d.rectangle([px, py, px + size, py + size], fill=(238, 234, 226), outline=(210, 204, 194))
                ar_text(d, (px + size // 2, py + size // 2), 'ناقصة', f_ar, (150, 144, 136), anchor='mm')
            else:
                page.paste(pic, (px + (size - pic.width) // 2, py + (size - pic.height) // 2))
            # muscle map column
            mx = px + size + 34
            mw = 360
            if row['_primary'] in NON_MUSCLE:
                d.rectangle([mx, py, mx + mw, py + size], fill=(238, 234, 226), outline=(210, 204, 194))
                label = 'تمرين مرونة' if row['_primary'] == 'mobility' else 'تمرين قلبي'
                ar_text(d, (mx + mw // 2, py + size // 2), label, f_ar, (120, 116, 110), anchor='mm')
            else:
                page.paste(body_map(row['_primary'], row['_secondary'], mw, size), (mx, py))
            # text column: everything stays inside it
            tx0, tx1 = mx + mw + 30, PAGE[0] - 40
            col_w = tx1 - tx0
            ty = y + 26
            for line in wrap(row['الاسم العربي'], f_ar, col_w):
                ar_text(d, (tx1, ty), line, f_ar, INK)
                ty += 44
            ty += 4
            for line in wrap(row['الاسم الإنجليزي'], f_en, col_w):
                lat_text(d, (tx0, ty), line, f_en, (120, 116, 110))
                ty += 28
            d.ellipse([tx1 - 62, y + row_h - 96, tx1, y + row_h - 34], fill=INK)
            d.text((tx1 - 31, y + row_h - 65), row['رقم'], font=f_en_b, fill=(255, 255, 255), anchor='mm')
        pages.append(page)

    out = '/downloads/fiteg-review.pdf'
    pages[0].save(out, save_all=True, append_images=pages[1:], resolution=150.0)
    print('pdf', out, len(pages), 'pages')
    if '--png' in sys.argv:
        which = [1, 2, 3]
        if '--pages' in sys.argv:
            which = [int(x) for x in sys.argv[sys.argv.index('--pages') + 1].split(',')]
        for i in which:
            if 1 <= i <= len(pages):
                pages[i - 1].save(f'/downloads/review_page_{i}.png')


if __name__ == '__main__':
    main()
