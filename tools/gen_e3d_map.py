#!/usr/bin/env python3
"""Write lib/features/exercises/e3d_map.dart from data/e3d_map.json.

The mapping is curated by hand in the JSON (same movement, same equipment,
same body position) and this script only turns it into the const map the app
reads, so adding a clip is a JSON edit plus this run.

    python3 tools/gen_e3d_map.py
"""
import json

SRC = 'data/e3d_map.json'
OUT = 'lib/features/exercises/e3d_map.dart'

TAIL = """// GENERATED from the curated mapping (same movement, same equipment, same
// body position). Do not edit by hand: see data/e3d_map.json.

/// FitEG exercise slug -> exercise id inside the bundled exercise_player_3d
/// TTF1 dataset (assets/e3d). Empty when the exercise has no 3D clip.
const Map<String, String> kE3dExerciseIds = <String, String>{
"""

FOOT = """};

/// The still of an exercise's 3D model, or null when it has no model.
String? e3dThumbFor(String? slug) =>
    kE3dExerciseIds.containsKey(slug) ? 'assets/media/e3d_thumbs/$slug.webp' : null;
"""


def main() -> None:
    m = json.load(open(SRC, encoding='utf-8'))['exercises']
    body = ''.join(f"  '{slug}': '{m[slug]}',\n" for slug in sorted(m))
    open(OUT, 'w', encoding='utf-8').write(TAIL + body + FOOT)
    print(f'wrote {OUT}: {len(m)} exercises')


if __name__ == '__main__':
    main()
