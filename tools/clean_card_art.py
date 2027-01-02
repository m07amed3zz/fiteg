#!/usr/bin/env python3
"""Take the old template's gold marks out of an old card's artwork.

The twelve older programs have no original photograph left: their artwork only
exists inside the cards the old template drew, and that template painted a gold
frame, a gold corner and a gold diagonal across the picture. This finds those
gold strokes above the panel and fills them from their own surroundings, so the
new card is built on the photograph and the gym behind it with nothing of the
old template left inside it.

    python3 tools/clean_card_art.py in.jpg out.jpg
"""
import sys

from PIL import Image, ImageDraw, ImageFilter

PANEL_TOP = int(1173 * 0.636)
EDGE = 2           # the very border belongs to the new frame, not to the picture
HUE = (18, 62)     # gold sits here in degrees; skin in shadow sits lower
SAT = 0.22
VAL = 0.22


def gold_mask(img):
    """Where the picture carries gold: the stroke, the frame, the corner mark."""
    w, h = img.size
    hsv = img.convert('HSV')
    px = hsv.load()
    mask = Image.new('L', (w, h), 0)
    draw = ImageDraw.Draw(mask)
    for y in range(EDGE, PANEL_TOP):
        for x in range(EDGE, w - EDGE):
            hue, sat, val = px[x, y]
            deg = hue * 360 / 255
            if HUE[0] <= deg <= HUE[1] and sat / 255 >= SAT and val / 255 >= VAL:
                draw.point((x, y), fill=255)
    return mask


def clean(src, dst, passes=3):
    img = Image.open(src).convert('RGB')
    total = 0
    for i in range(passes):
        mask = gold_mask(img)
        if not mask.getbbox():
            break
        grown = mask.filter(ImageFilter.MaxFilter(19))
        # The fill comes from the picture itself: a bright stroke does not
        # survive a wide median, so what is left is the gym behind it.
        fill = img.filter(ImageFilter.MedianFilter(23))
        soft = grown.filter(ImageFilter.GaussianBlur(5))
        img = Image.composite(fill, img, soft)
        hard = grown.point(lambda v: 255 if v > 190 else 0)
        img = Image.composite(fill.filter(ImageFilter.MedianFilter(19)), img, hard)
        total += mask.histogram()[255]
    img.save(dst, 'JPEG', quality=95)
    print(f'{dst}: covered {total} px over {passes} passes')
    return total


if __name__ == '__main__':
    clean(sys.argv[1], sys.argv[2])
