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


def main():
    bg_path, out, lang, title, muscles, days = sys.argv[1:7]
    rtl = lang == 'ar'
    img = Image.open(bg_path).convert('RGB')
    # Cover-crop to the card's shape, keeping the subject centred.
    scale = max(W / img.width, H / img.height)
    img = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
    left = (img.width - W) // 2
    top = (img.height - H) // 2
    img = img.crop((left, top, left + W, top + H))
    d = ImageDraw.Draw(img, 'RGBA')

    panel_top = int(H * 0.636)
    for y in range(panel_top, H):
        t = (y - panel_top) / max(1, H - panel_top)
        c = tuple(int(PANEL[i] + (6 if i == 0 else 5 if i == 1 else 4) * (1 - t)) for i in range(3))
        d.line([(0, y), (W, y)], fill=c)

    # The corner wedge: a teal triangle with the gold stripe along its edge.
    wedge_h = int(H * 0.155)
    wedge_w = int(W * 0.11)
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

    title_font = fit(d, title, f_title_path, 76, W - 120, weight='Bold' if not rtl else None)
    mus_font = fit(d, muscles, f_mid_path, 38, W - 160, weight='SemiBold' if not rtl else None)
    day_font = fit(d, days, f_mid_path, 52, W - 240, weight='Bold' if not rtl else None)

    d.text((W // 2, panel_top + int(H * 0.045)), title, font=title_font, fill=(255, 255, 255),
           anchor='ma', **anchor_dir)
    # The muscle line: the parts with a drawn dot between them, because neither
    # font carries a bullet and a missing glyph shows as a box.
    parts = [p.strip() for p in muscles.split('•') if p.strip()]
    if rtl:
        parts = list(reversed(parts))
    widths = [d.textlength(p, font=mus_font) for p in parts]
    dot_r, gap = 4, 14
    total = sum(widths) + (len(parts) - 1) * (2 * dot_r + 2 * gap)
    x = (W - total) / 2 if not rtl else (W - total) / 2
    y_mus = panel_top + int(H * 0.145)
    for i, part in enumerate(parts):
        d.text((x, y_mus), part, font=mus_font, fill=(214, 214, 214), anchor='la' if not rtl else 'ra',
               **anchor_dir)
        x += widths[i]
        if i < len(parts) - 1:
            cx = x + gap + dot_r
            cy = y_mus + mus_font.size * 0.72
            d.ellipse([cx - dot_r, cy - dot_r, cx + dot_r, cy + dot_r], fill=(214, 214, 214))
            x += 2 * gap + 2 * dot_r
    d.line([(int(W * 0.085), int(H * 0.878)), (int(W * 0.915), int(H * 0.878))], fill=GOLD, width=2)
    d.text((W // 2, int(H * 0.905)), days, font=day_font, fill=GOLD, anchor='ma', **anchor_dir)

    img.save(out, 'JPEG', quality=92, optimize=True)
    print(out, img.size)


if __name__ == '__main__':
    main()
