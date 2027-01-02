#!/usr/bin/env python3
"""Draw a program's two cards together: the Arabic one and the English one.

A program is never shipped with one card. Every program in
`assets/seed/programs.json` gets a pair, drawn from the program's own data: its
name, the muscles it trains and its day count. There is no single-language mode
here on purpose, so a card cannot be made for one language and forgotten for
the other.

    python3 tools/make_program_covers.py prog_ppl            # both cards
    python3 tools/make_program_covers.py prog_ppl --bg photo.png
    python3 tools/make_program_covers.py --check             # every program

`--check` is what CI runs before a program ships: it fails when a program has
no card, when a card is missing in either language, or when a card is not the
card's shape. A new program needs a background photo (`--bg`); a program whose
card already exists is redrawn from its own artwork.
"""
import json
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_program_cover import W, H, render  # noqa: E402

SEED = 'assets/seed/programs.json'
OUT_DIR = 'assets/covers/photos'
MIN_BYTES = 40000

# The muscle a row trains, named the way a card names it: the specific muscle
# the program works, not a broad area, because that is what he reads on a card.
MUSCLE_NAMES = {
    'chest': ('الصدر', 'Chest'),
    'lats': ('اللاتس', 'Lats'),
    'upper_back': ('أعلى الظهر', 'Upper back'),
    'traps': ('الترابيس', 'Traps'),
    'lower_back': ('أسفل الظهر', 'Lower back'),
    'shoulders_front': ('الكتف الأمامي', 'Front delts'),
    'shoulders_side': ('الكتف الجانبي', 'Side delts'),
    'shoulders_rear': ('الكتف الخلفي', 'Rear delts'),
    'biceps': ('البايسبس', 'Biceps'),
    'triceps': ('الترايسبس', 'Triceps'),
    'quads': ('الفخذ الأمامي', 'Quads'),
    'hamstrings': ('الفخذ الخلفي', 'Hamstrings'),
    'glutes': ('المؤخرة', 'Glutes'),
    'adductors': ('الضمّاد', 'Adductors'),
    'abductors': ('المبعّدات', 'Abductors'),
    'calves': ('السمانة', 'Calves'),
    'abs': ('البطن', 'Abs'),
    'obliques': ('الجانبية', 'Obliques'),
}

AR_DIGITS = str.maketrans('0123456789', '٠١٢٣٤٥٦٧٨٩')


def slug_of(program_id):
    """`prog_home_fb` is the card `homefb`: the file names the library already has."""
    return program_id.replace('prog_', '').replace('_', '')


def muscles_of(program, lang):
    """The card's muscle line: the three muscles the program works most.

    Counted over the whole program, ties going to the muscle that comes first,
    so the line names what the program is actually built on and reads the same
    way on every card.
    """
    at = 0 if lang == 'ar' else 1
    counts = {}
    order = {}
    for i, day in enumerate(program.get('days', [])):
        for row in day.get('exercises', []):
            key = row.get('muscle')
            if key not in MUSCLE_NAMES:
                continue
            counts[key] = counts.get(key, 0) + 1
            order.setdefault(key, len(order))
    best = sorted(counts, key=lambda k: (-counts[k], order[k]))
    return [MUSCLE_NAMES[k][at] for k in best[:3]]


# The Arabic face carries no dash, dot or slash glyph: a character it does not
# have prints as an empty box on the card. The seed writes titles with "/" and
# "—", so every one of them becomes the Arabic comma before it is drawn.
AR_PUNCTUATION = {'/': '،', '—': '،', '–': '،', '·': '،', '•': '،', '|': '،'}


def ar_title(program):
    title = program['name_ar']
    for bad, good in AR_PUNCTUATION.items():
        title = title.replace(bad, good)
    return ' '.join(title.split())


def day_line(program, lang):
    n = program.get('days_count') or len(program.get('days', []))
    if lang == 'ar':
        return f'{str(n).translate(AR_DIGITS)} أيام'
    return f'{n} days'


def card_paths(slug):
    return (os.path.join(OUT_DIR, f'{slug}_ar.jpg'), os.path.join(OUT_DIR, f'{slug}_en.jpg'))


def check_card(path):
    """What a shipped card must be: there, the card's shape, and not a stub."""
    if not os.path.exists(path):
        return f'{path}: missing'
    if os.path.getsize(path) < MIN_BYTES:
        return f'{path}: only {os.path.getsize(path)} bytes'
    with Image.open(path) as img:
        if img.size != (W, H):
            return f'{path}: {img.size[0]}x{img.size[1]}, expected {W}x{H}'
    return None


def programs():
    with open(SEED, encoding='utf-8') as f:
        data = json.load(f)
    # The user's own program is not a library card: it has no cover.
    return [p for p in data['programs'] if not p['id'].startswith('prog_mohamed')]


def check():
    problems = []
    for program in programs():
        slug = slug_of(program['id'])
        for path in card_paths(slug):
            problem = check_card(path)
            if problem:
                problems.append(f"{program['id']}: {problem}")
    for problem in problems:
        print('FAIL', problem)
    print(f'{len(programs())} programs, {len(problems)} problems')
    return 1 if problems else 0


def draw(program_id, bg=None, bg_en=None, art_only=False, focus='auto', fit='auto'):
    program = next((p for p in programs() if p['id'] == program_id), None)
    if program is None:
        print(f'no program {program_id} in {SEED}')
        return 1
    slug = slug_of(program_id)
    ar_out, en_out = card_paths(slug)
    for lang, out, given in (('ar', ar_out, bg), ('en', en_out, bg_en or bg)):
        art_only = art_only or given is None
        if art_only and not os.path.exists(out):
            print(f'{program_id} is new: pass --bg with its background photo')
            return 1
        render(
            given or out,
            out,
            lang,
            ar_title(program) if lang == 'ar' else program['name_en'],
            ' - '.join(muscles_of(program, lang)),
            day_line(program, lang),
            art_only=art_only,
            focus=focus,
            fitmode=fit,
        )
    problems = [p for p in (check_card(ar_out), check_card(en_out)) if p]
    for problem in problems:
        print('FAIL', problem)
    return 1 if problems else 0


def main():
    args = sys.argv[1:]
    if '--check' in args or not args:
        return check()
    def value(flag):
        return args[args.index(flag) + 1] if flag in args else None

    bg, bg_en = value('--bg'), value('--bg-en')
    focus = value('--focus') or 'auto'
    fit = value('--fit') or 'auto'
    program_id = next(a for a in args if not a.startswith('--') and a not in (bg, bg_en))
    return draw(program_id, bg, bg_en, art_only='--art-only' in args, focus=focus, fit=fit)


if __name__ == '__main__':
    sys.exit(main())
