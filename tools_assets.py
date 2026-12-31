#!/usr/bin/env python3
"""Rebuild the FitEG asset packs that the source archive does not ship.

The final archive left out assets/media (fetchable with tools_fetch_edb_media.py)
and also assets/art, assets/covers, assets/bg, assets/food_images,
assets/lottie and assets/repdb/muscle_map. This script regenerates stand-ins
from the seed data so the app builds and shows no broken images.

  * assets/art/<slug>/1..3.webp  three frames per exercise, cut from the
    ExerciseDB clip when the exercise has one (start / middle / end), otherwise
    a neutral line-art placeholder that the AI pass replaces.
  * assets/covers/<id>_{ar,en}.webp  program covers, generated from programs.json
  * assets/bg/*.jpg  dark stage backgrounds
  * assets/food_images/<slug>.webp  category-tinted tiles with the dish emoji
  * assets/repdb/muscle_map/*  front body + one white overlay per muscle
"""
import json, os, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.abspath(__file__))
if not os.path.exists(os.path.join(ROOT, 'pubspec.yaml')):
    ROOT = os.path.expanduser('~/fiteg')
AR = lambda *p: os.path.join(ROOT, *p)

NOTO_B = AR('assets/fonts/Cairo-var.ttf')
NOTO_M = AR('assets/fonts/Cairo-var.ttf')
EMOJI = AR('assets/fonts/FitEGEmoji.ttf')

INK = (16, 17, 20)
ACCENT = (255, 122, 26)
TEAL = (38, 198, 218)


# ---------------------------------------------------------------- art frames
def gif_frames(path, count=3):
    """start / middle / end frames of a clip, square, ready to save."""
    out = []
    try:
        im = Image.open(path)
        n = getattr(im, 'n_frames', 1)
        picks = [0, n // 2, n - 1] if n > 2 else [0, 0, 0]
        for p in picks[:count]:
            im.seek(p)
            f = im.convert('RGB')
            out.append(f)
    except Exception as e:
        print('  gif fail', path, e)
    return out


def placeholder_frames(size=200):
    """Neutral pictogram stand-in until the AI frames land: one figure on cream."""
    base = Image.new('RGB', (size, size), (247, 244, 239))
    d = ImageDraw.Draw(base)
    g = (58, 62, 70)
    cx = size // 2
    hr = size * 0.070
    hy = size * 0.185
    d.ellipse([cx - hr, hy - hr, cx + hr, hy + hr], fill=g)
    tw = size * 0.085                       # torso half width
    d.polygon([(cx - tw, size * 0.30), (cx + tw, size * 0.30),
               (cx + tw * 1.15, size * 0.60), (cx - tw * 1.15, size * 0.60)], fill=g)
    lw = int(size * 0.055)
    for s2 in (-1, 1):
        d.line([(cx + s2 * tw, size * 0.33), (cx + s2 * size * 0.20, size * 0.50),
                (cx + s2 * size * 0.22, size * 0.62)], fill=g, width=lw, joint='curve')
        d.line([(cx + s2 * size * 0.045, size * 0.60), (cx + s2 * size * 0.085, size * 0.83)],
               fill=g, width=int(lw * 1.15))
    return [base, base, base]


def build_art():
    ex = json.load(open(AR('assets/seed/exercises.json')))['exercises']
    demo = json.load(open(AR('assets/seed/demo_index.json')))['exercises']
    made = cut = 0
    for e in ex:
        slug = e['slug']
        out = AR('assets/art', slug)
        if os.path.isdir(out) and os.path.exists(os.path.join(out, '1.webp')):
            continue
        os.makedirs(out, exist_ok=True)
        frames = []
        clip = demo.get(slug)
        if clip:
            gif = AR(clip)
            if os.path.exists(gif):
                frames = gif_frames(gif)
        if len(frames) == 3:
            cut += 1
        else:
            frames = placeholder_frames()
        for i, f in enumerate(frames, 1):
            f = f.resize((200, 200), Image.LANCZOS) if f.size[0] != 200 else f
            f.save(os.path.join(out, f'{i}.webp'), 'WEBP', quality=78, method=4)
        made += 1
    print(f'art: {made} exercises ({cut} from clips, {made - cut} placeholders)')


# -------------------------------------------------------------------- covers
def grad(size, top, bottom, diag=True):
    w, h = size
    img = Image.new('RGB', size, bottom)
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / max(1, h - 1)
        c = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        d.line([(0, y), (w, y)], fill=c)
    if diag:
        glow = Image.new('L', size, 0)
        gd = ImageDraw.Draw(glow)
        gd.ellipse([-w * 0.35, -h * 0.6, w * 0.95, h * 0.75], fill=90)
        glow = glow.filter(ImageFilter.GaussianBlur(w // 8))
        img = Image.composite(Image.new('RGB', size, (52, 40, 30)), img, glow.point(lambda v: int(v * 0.55)))
    return img


def fit_font(path, text, max_w, start):
    size = start
    while size > 12:
        f = ImageFont.truetype(path, size)
        if f.getbbox(text)[2] <= max_w:
            return f
        size -= 4
    return ImageFont.truetype(path, 12)


def build_covers():
    progs = json.load(open(AR('assets/seed/programs.json')))['programs']
    os.makedirs(AR('assets/covers'), exist_ok=True)
    W, H = 1200, 675
    for p in progs:
        for lang, key in (('ar', 'cover_ar'), ('en', 'cover_en')):
            name = (p['name_ar'] if lang == 'ar' else p['name_en']).replace('/', '·')
            tag = p.get('tagline_ar' if lang == 'ar' else 'tagline_en', '').replace('/', '·')
            img = grad((W, H), (22, 24, 28), (9, 10, 12))
            d = ImageDraw.Draw(img)
            # accent bar + soft rule
            d.rectangle([64, 96, 74, 210], fill=ACCENT)
            font_path = NOTO_B if lang == 'ar' else NOTO_M
            f1 = fit_font(font_path, name, W - 200, 92)
            f2 = fit_font(font_path, tag, W - 200, 40)
            f3 = ImageFont.truetype(NOTO_M, 30)
            if lang == 'ar':
                d.text((W - 96, 90), name, font=f1, fill=(255, 255, 255), anchor='ra')
                d.text((W - 96, 230), tag, font=f2, fill=(214, 210, 202), anchor='ra')
                d.text((W - 96, H - 84), 'FitEG', font=f3, fill=(140, 138, 132), anchor='ra')
            else:
                d.text((110, 90), name, font=f1, fill=(255, 255, 255), anchor='la')
                d.text((110, 230), tag, font=f2, fill=(214, 210, 202), anchor='la')
                d.text((110, H - 84), 'FitEG', font=f3, fill=(140, 138, 132), anchor='la')
            for i in range(3):
                y = H - 150 + i * 18
                d.line([(W * 0.55, y), (W - 64, y)], fill=(30, 32, 36), width=2)
            path = AR('assets/covers', f"{p['id'].replace('prog_', '')}_{lang}.webp")
            img.save(path, 'WEBP', quality=76, method=4)
            p[key] = f"assets/covers/{p['id'].replace('prog_', '')}_{lang}.webp"
    json.dump(json.load(open(AR('assets/seed/programs.json'))), open('/tmp/_p.json', 'w'))
    raw = json.load(open(AR('assets/seed/programs.json')))
    for pr, src in zip(raw['programs'], progs):
        pr['cover_ar'] = src['cover_ar']
        pr['cover_en'] = src['cover_en']
    with open(AR('assets/seed/programs.json'), 'w') as fh:
        json.dump(raw, fh, ensure_ascii=False, separators=(',', ':'))
    print(f'covers: {len(progs) * 2}')


# ------------------------------------------------------------------ backdrops
def build_bg():
    """No longer generated: assets/bg holds real photographs, and this step
    used to overwrite them with synthetic gradients on every build, which is
    why the backdrop looked like an empty tint on the phone and in every
    screenshot. Kept as a no-op so old invocations stay harmless."""
    print('bg: kept (the photographs in assets/bg are not generated)')
    return


def _build_bg_gradients():
    import random
    os.makedirs(AR('assets/bg'), exist_ok=True)
    random.seed(7)
    for name, tint in (('program_scene', (26, 28, 34)), ('gym_1', (22, 24, 28)),
                       ('gym_2', (28, 24, 22)), ('gym_3', (20, 26, 26))):
        W, H = 900, 1600
        img = grad((W, H), tint, (7, 8, 9))
        d = ImageDraw.Draw(img, 'RGBA')
        for _ in range(14):                       # soft light shafts
            x = random.randint(-200, W + 200)
            d.polygon([(x, 0), (x + random.randint(60, 220), 0),
                       (x + random.randint(-160, 160), H), (x - 120, H)],
                      fill=(255, 255, 255, random.randint(4, 10)))
        img = img.filter(ImageFilter.GaussianBlur(1.2))
        # vignette
        mask = Image.new('L', (W, H), 0)
        md = ImageDraw.Draw(mask)
        md.ellipse([-W * 0.25, -H * 0.15, W * 1.25, H * 1.15], fill=255)
        mask = mask.filter(ImageFilter.GaussianBlur(120))
        img = Image.composite(img, Image.new('RGB', (W, H), (4, 4, 5)), mask)
        img.save(AR('assets/bg', name + '.jpg'), 'JPEG', quality=78, optimize=True)
    print('bg: 4')


# --------------------------------------------------------------- food tiles
CAT_COLOR = {
    'meat': (128, 54, 44), 'dish': (150, 88, 40), 'veg': (54, 104, 58),
    'bread': (150, 112, 56), 'grain': (140, 116, 62), 'pantry': (96, 88, 74),
    'sweet': (150, 66, 96), 'fruit': (140, 74, 44), 'drink': (48, 92, 120),
    'dairy': (128, 128, 138), 'fish': (52, 96, 116), 'legume': (122, 96, 58),
    'snack': (128, 96, 60), 'nut': (118, 86, 52), 'egg': (150, 132, 72),
    'street': (140, 82, 44), 'supp': (80, 84, 96),
}
CAT_EMOJI = {
    'meat': '🥩', 'dish': '🍲', 'veg': '🥗', 'bread': '🍞', 'grain': '🌾',
    'pantry': '🧂', 'sweet': '🍰', 'fruit': '🍎', 'drink': '🥤', 'dairy': '🧀',
    'fish': '🐟', 'legume': '🫘', 'snack': '🍿', 'nut': '🥜', 'egg': '🥚',
    'street': '🌯', 'supp': '💊',
}


def build_food_images():
    foods = json.load(open(AR('assets/seed/foods.json')))
    lst = foods['foods']
    os.makedirs(AR('assets/food_images'), exist_ok=True)
    n = 0
    for x in lst:
        img_path = x.get('image')
        if not img_path:
            continue
        base = CAT_COLOR.get(x.get('category'), (90, 90, 96))
        tile = grad((320, 320), tuple(min(255, int(c * 1.45)) for c in base), base)
        d = ImageDraw.Draw(tile)
        d.ellipse([52, 52, 268, 268], outline=(255, 255, 255, 90), width=3)
        d.ellipse([86, 86, 234, 234], fill=(0, 0, 0, 28))
        letter = (x.get('ar') or x.get('en') or '?').strip()[0]
        f = ImageFont.truetype(NOTO_B, 120)
        d.text((160, 156), letter, font=f, fill=(255, 255, 255), anchor='mm')
        new = 'assets/food_images/%s.webp' % x['slug']
        tile.save(AR(new), 'WEBP', quality=70, method=4)
        x['image'] = new
        n += 1
    with open(AR('assets/seed/foods.json'), 'w') as fh:
        json.dump(foods, fh, ensure_ascii=False, separators=(',', ':'))
    print('food images:', n)


# --------------------------------------------------------------- muscle map
W_, H_ = 1510, 4064


def _body():
    img = Image.new('RGBA', (W_, H_), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    skin = (226, 221, 212, 255)
    cx = W_ // 2
    d.ellipse([cx - 128, 150, cx + 128, 470], fill=skin)                  # head
    d.rectangle([cx - 62, 460, cx + 62, 540], fill=skin)                  # neck
    d.rounded_rectangle([cx - 430, 520, cx + 430, 1180], 90, fill=skin)   # chest
    d.rounded_rectangle([cx - 330, 1120, cx + 330, 1720], 70, fill=skin)  # abdomen
    d.rounded_rectangle([cx - 400, 1660, cx + 400, 2010], 80, fill=skin)  # hips
    for s in (-1, 1):
        x0 = cx + s * 430
        d.rounded_rectangle([min(x0, x0 + s * 175), 560, max(x0, x0 + s * 175), 1160], 80, fill=skin)   # upper arm
        d.rounded_rectangle([min(x0 + s * 20, x0 + s * 195), 1140, max(x0 + s * 20, x0 + s * 195), 1760], 70, fill=skin)  # forearm
        d.ellipse([min(x0 + s * 10, x0 + s * 205), 1740, max(x0 + s * 10, x0 + s * 205), 1900], fill=skin)  # hand
        d.rounded_rectangle([cx - 350 + s * 0, 1980, cx + 350, 2010], 10, fill=skin)
        lx = cx + s * 185
        d.rounded_rectangle([min(lx - 165, lx + 165), 1980, max(lx - 165, lx + 165), 2880], 120, fill=skin)  # thigh
        d.rounded_rectangle([min(lx - 125, lx + 125), 2860, max(lx - 125, lx + 125), 3620], 110, fill=skin)  # calf
        d.rounded_rectangle([min(lx - 110, lx + 130), 3600, max(lx - 110, lx + 130), 3820], 50, fill=skin)   # foot
    return img


def _overlay(shape):
    img = Image.new('RGBA', (W_, H_), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    shape(d)
    return img


def build_muscle_map():
    out = AR('assets/repdb/muscle_map')
    os.makedirs(out, exist_ok=True)
    base = _body()
    base.convert('RGB').save(os.path.join(out, 'front_base.webp'), 'WEBP', quality=82, method=4)
    cx = W_ // 2
    white = (255, 255, 255, 255)
    layers = {}

    def pectoralis(d):
        for s in (-1, 1):
            d.rounded_rectangle([cx + s * 40 if s < 0 else cx + 40, 620,
                                 cx - 40 if s < 0 else cx + 360, 980], 70, fill=white)

    def deltoids(d):
        for s in (-1, 1):
            x0 = cx + s * 330
            d.ellipse([min(x0, x0 + s * 220), 540, max(x0, x0 + s * 220), 830], fill=white)

    def biceps(d):
        for s in (-1, 1):
            x0 = cx + s * 445
            d.ellipse([min(x0, x0 + s * 150), 860, max(x0, x0 + s * 150), 1140], fill=white)

    def abdominals(d):
        d.rounded_rectangle([cx - 270, 1060, cx + 270, 1560], 60, fill=white)

    def rectus_femoris(d):
        for s in (-1, 1):
            lx = cx + s * 185
            d.rounded_rectangle([min(lx - 130, lx + 130), 2060, max(lx - 130, lx + 130), 2760], 100, fill=white)

    for name, fn in (('pectoralis_major', pectoralis), ('deltoids', deltoids),
                     ('biceps_brachii', biceps), ('abdominals', abdominals),
                     ('rectus_femoris', rectus_femoris)):
        for side in ('L', 'R'):
            fn_name = f'front_{name}_{side}'
            _overlay(fn).save(os.path.join(out, fn_name + '.webp'), 'WEBP', quality=80, method=4)
            layers[fn_name] = True
    manifest = {'front': {'muscles': [{'file': k + '.webp'} for k in layers]}}
    json.dump(manifest, open(os.path.join(out, 'manifest.json'), 'w'), separators=(',', ':'))
    print('muscle map: base +', len(layers), 'overlays')


if __name__ == '__main__':
    import sys
    which = sys.argv[1:] or ['art', 'covers', 'food', 'map']
    if 'art' in which:
        build_art()
    if 'covers' in which:
        build_covers()
    if 'bg' in which:
        build_bg()
    if 'food' in which:
        build_food_images()
    if 'map' in which:
        build_muscle_map()
