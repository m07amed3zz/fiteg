#!/usr/bin/env python3
"""Build a program cover in the same design as the twelve existing ones.

The background is a photographic gym frame; the frame, the teal corner wedge,
the dark panel and the type are drawn here so every card in the library carries
the same layout and the same type.

    python3 tools/make_program_cover.py <background.png> <out.jpg> <lang> \
        "<title>" "<muscle line>" "<day line>"
"""
import sys
from PIL import Image, ImageDraw, ImageFont

W, H = 1024, 1173
GOLD = (201, 162, 39)
TEAL = (16, 45, 42)
PANEL = (14, 14, 14)
AR_FONT = 'assets/fonts/NotoSansArabic-Bold.ttf'
AR_MED = 'assets/fonts/NotoSansArabic-SemiBold.ttf'
EN_FONT = 'assets/fonts/Cairo-var.ttf'


def fit(draw, text, path, size, max_w, weight=None):
    font = ImageFont.truetype(path, size)
    if weight:
        try:
            font.set_variation_by_name(weight)
        except Exception:
            pass
    while draw.textlength(text, font=font) > max_w and size > 18:
        size -= 2
        font = ImageFont.truetype(path, size)
        if weight:
            try:
                font.set_variation_by_name(weight)
            except Exception:
                pass
    return font


def render(bg_path, out, lang, title, muscles, days, art_only=False, focus='auto', fitmode='auto'):
    """Draw one card. Every card is drawn here, so every card looks the same."""
    rtl = lang == 'ar'
    img = Image.open(bg_path).convert('RGB')
    panel_top = int(H * 0.636)
    if art_only:
        # The input is the artwork above an older card's panel: it takes the top
        # of the card, and the panel below is painted fresh.
        inset_x = int(img.width * 0.015)
        inset_y = int(img.height * 0.015)
        art = img.crop((inset_x, inset_y, img.width - inset_x, img.height))
        scale = W / art.width
        art = art.resize((W, max(1, round(art.height * scale))), Image.LANCZOS)
        art = art.crop((0, 0, W, min(art.height, panel_top)))
        img = Image.new('RGB', (W, H), PANEL)
        img.paste(art, (0, 0))
    elif (fitmode == 'panel' or (fitmode == 'auto' and img.width / img.height > W / H)):
        # A wide picture goes in whole, above the panel, instead of being
        # cropped to the card's tall shape: the panel would otherwise eat the
        # bottom third, which is exactly where a bar or a weight sits. Nothing
        # of the picture is lost, only the sides are trimmed to fit the width.
        scale = max(W / img.width, panel_top / img.height)
        img = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
        left = (img.width - W) // 2
        img = img.crop((left, 0, left + W, min(img.height, panel_top)))
        canvas = Image.new('RGB', (W, H), PANEL)
        canvas.paste(img, (0, 0))
        img = canvas
    else:
        # Cover-crop to the card's shape, keeping the subject centred.
        scale = max(W / img.width, H / img.height)
        img = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
        left = (img.width - W) // 2
        # Where the crop sits vertically. A wide picture is usually framed with
        # the athlete's head near the top and empty floor at the bottom, so a
        # centred crop would cut the head off and keep the floor; 'auto' leans
        # towards the top on a landscape source and centres everything else.
        if focus == 'top':
            # Aligned to the top edge: nothing is taken off the head. What the
            # crop drops comes off the bottom, which the panel covers anyway.
            bias = 0.0
        elif focus == 'bottom':
            bias = 0.84
        elif focus == 'center':
            bias = 0.5
        else:
            bias = 0.16 if img.width > img.height else 0.5
        top = int((img.height - H) * bias)
        top = max(0, min(top, img.height - H))
        img = img.crop((left, top, left + W, top + H))
    d = ImageDraw.Draw(img, 'RGBA')

    for y in range(panel_top, H):
        t = (y - panel_top) / max(1, H - panel_top)
        c = tuple(int(PANEL[i] + (6 if i == 0 else 5 if i == 1 else 4) * (1 - t)) for i in range(3))
        d.line([(0, y), (W, y)], fill=c)

    # The corner wedge: a teal triangle with the gold stripe along its edge.
    wedge_h = int(H * 0.235)
    wedge_w = int(W * 0.185)
    d.polygon([(0, 0), (0, wedge_h), (wedge_w, 0)], fill=TEAL + (255,))
    d.line([(0, wedge_h), (wedge_w, 0)], fill=GOLD, width=6)

    # The gold frame.
    m = 8
    d.rounded_rectangle([m, m, W - m, H - m], radius=14, outline=GOLD, width=3)

    if rtl:
        f_title_path, f_mid_path = AR_FONT, AR_MED
        anchor_dir = dict(direction='rtl', language='ar')
    else:
        f_title_path, f_mid_path = EN_FONT, EN_FONT
        anchor_dir = {}

    if rtl:
        title = title.replace('/', '،')
    title_font = fit(d, title, f_title_path, 76, W - 120, weight='Bold' if not rtl else None)
    mus_font = fit(d, muscles, f_mid_path, 38, W - 160, weight='SemiBold' if not rtl else None)
    day_font = fit(d, days, f_mid_path, 52, W - 240, weight='Bold' if not rtl else None)

    d.text((W // 2, panel_top + int(H * 0.04)), title, font=title_font, fill=(255, 255, 255),
           anchor='ma', **anchor_dir)
    # The muscle line: one centred line with a plain hyphen between the parts,
    # the separator he asked for. Drawn as a single string so its centre is the
    # card's centre, whatever the language.
    line = muscles.replace('•', '-').replace('  ', ' ')
    parts = [p.strip(' -') for p in line.split('-') if p.strip(' -')]
    sep = ' - '
    joined = sep.join(parts)
    d.text((W // 2, panel_top + int(H * 0.175)), joined, font=mus_font, fill=(214, 214, 214),
           anchor='mm', **anchor_dir)
    d.line([(int(W * 0.085), int(H * 0.878)), (int(W * 0.915), int(H * 0.878))], fill=GOLD, width=2)
    d.text((W // 2, int(H * 0.905)), days, font=day_font, fill=GOLD, anchor='ma', **anchor_dir)

    img.save(out, 'JPEG', quality=92, optimize=True)
    print(out, img.size)
    return out


def main():
    args = [a for a in sys.argv[1:] if a != '--art-only']
    art_only = '--art-only' in sys.argv
    bg_path, out, lang, title, muscles, days = args[:6]
    render(bg_path, out, lang, title, muscles, days, art_only=art_only)


if __name__ == '__main__':
    main()
