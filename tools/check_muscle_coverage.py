#!/usr/bin/env python3
"""Every muscle the catalogue targets must have a shape on the body map.

Reads the path keys out of `lib/features/exercises/body_paths.dart`, the alias
table out of `lib/features/exercises/muscle_map.dart`, and the 381 exercises out
of `assets/seed/exercises.json`. Exits non-zero if a targeted muscle cannot be
drawn, so a build can refuse a catalogue that would show a grey body.

  python3 tools/check_muscle_coverage.py
"""
import json, os, re, sys
from collections import Counter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PATHS = os.path.join(ROOT, 'lib/features/exercises/body_paths.dart')
MAP = os.path.join(ROOT, 'lib/features/exercises/muscle_map.dart')


def drawn():
    src = open(PATHS, encoding='utf-8').read()
    keys = set(re.findall(r"^\s*'([a-z_]+)':\s*\[", src, re.M))
    return {k for k in keys if not k.startswith('_')}


def aliases():
    src = open(MAP, encoding='utf-8').read()
    block = src.split('kMuscleAliases', 1)[1].split('};', 1)[0]
    return dict(re.findall(r"'([a-z_]+)':\s*'([a-z_]+)'", block))


def non_muscle():
    src = open(MAP, encoding='utf-8').read()
    block = src.split('kNonMuscleTargets', 1)[1].split('};', 1)[0]
    return set(re.findall(r"'([a-z_]+)'", block))


def anatomy():
    """The Open-Muscle-Map layers the app now paints."""
    src = open(os.path.join(ROOT, 'lib/features/exercises/anatomy_map.dart'), encoding='utf-8').read()
    # the table itself, not the earlier mention in the widget's body
    block = src.rsplit('kAnatomyLayers', 1)[1].split('};', 1)[0]
    table = {}
    for code, body in re.findall(r"'([a-z_]+)':\s*\[(.*?)\],", block, re.S):
        table[code] = re.findall(r"\('(front|rear)',\s*'([a-z_]+)'\)", body)
    return table


def check_anatomy(rows, skip):
    table = anatomy()
    missing_codes, missing_files = {}, {}
    out = os.path.join(ROOT, 'assets/muscle_map')
    for r in rows:
        for code in [r['primary'], *(r.get('secondary') or [])]:
            if code in skip:
                continue
            layers = table.get(code)
            if not layers:
                missing_codes.setdefault(code, []).append(r['slug'])
                continue
            for view, mid in layers:
                if not os.path.exists(os.path.join(out, f'{view}_{mid}.png')):
                    missing_files.setdefault(f'{view}_{mid}', []).append(r['slug'])
    print(f'\nanatomical map: {len(table)} muscle codes mapped')
    if missing_codes:
        print('MISSING MAPPING:')
        for c, slugs in sorted(missing_codes.items()):
            print(f'  {c:<16} {len(slugs)} exercises, e.g. {", ".join(slugs[:3])}')
    if missing_files:
        print('MISSING LAYER FILES:')
        for f, slugs in sorted(missing_files.items()):
            print(f'  {f:<28} {len(slugs)} exercises')
    if not missing_codes and not missing_files:
        print('OK — every targeted muscle has a layer file on the anatomical map.')
        return True
    return False


def main():
    paths = drawn()
    alias = aliases()
    skip = non_muscle()
    rows = json.load(open(os.path.join(ROOT, 'assets/seed/exercises.json')))['exercises']

    counts = Counter()
    missing = {}
    for r in rows:
        for code in [r['primary'], *(r.get('secondary') or [])]:
            counts[code] += 1
            if code in skip:
                continue
            if (alias.get(code) or code) not in paths:
                missing.setdefault(code, []).append(r['slug'])

    print(f'path keys drawn : {len(paths)}  {sorted(paths)}')
    print(f'aliases         : {alias}')
    print(f'non-muscle      : {sorted(skip)}')
    print(f'muscle codes used by the catalogue: {len(counts)}')
    if missing:
        print('\nMISSING SHAPES — a body map would show grey for these:')
        for code, slugs in sorted(missing.items()):
            print(f'  {code:<16} {counts[code]:>3} exercises, e.g. {", ".join(slugs[:3])}')
        sys.exit(1)
    ok_anatomy = check_anatomy(rows, skip)
    if not ok_anatomy:
        sys.exit(1)
    print('\nOK — every targeted muscle has a shape.')
    for code, n in counts.most_common():
        mark = 'skip' if code in skip else ('alias->' + alias[code] if code in alias else 'drawn')
        print(f'  {code:<16} {n:>3}  {mark}')


if __name__ == '__main__':
    main()
