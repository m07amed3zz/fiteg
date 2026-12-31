#!/usr/bin/env python3
"""Keep only the exercises the app shows (the ones with a live 3D clip).

The catalogue file keeps all 381 exercises for reference, but every bundled
picture of an exercise the app no longer offers is dead weight in the APK, so
it is dropped here: the demo index is filtered first, then every media file,
phase frame and line-art folder that nothing references any more.

Run before `flutter build`:  python3 tools/prune_library.py
"""
import glob
import json
import os
import re
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main() -> int:
    keep = set(json.load(open(os.path.join(ROOT, 'data/e3d_map.json')))['exercises'])
    if not keep:
        print('no mapped exercises; refusing to prune')
        return 1

    # Anything a program can open still needs its picture, even when the
    # library no longer lists it.
    programs_path = os.path.join(ROOT, 'assets/seed/programs.json')
    if os.path.exists(programs_path):
        progs = json.load(open(programs_path)).get('programs', [])
        for prog in progs:
            for day in prog.get('days', []):
                for slot in day.get('exercises', []):
                    slug = slot.get('slug')
                    if slug:
                        keep.add(slug)

    # 1) The demo index: only the exercises the app shows.
    index_path = os.path.join(ROOT, 'assets/seed/demo_index.json')
    data = json.load(open(index_path))
    exercises = data.get('exercises', {})
    shown = {slug: path for slug, path in exercises.items() if slug in keep}
    data['exercises'] = shown
    json.dump(data, open(index_path, 'w'), ensure_ascii=False, indent=1)
    print(f'demo_index: {len(exercises)} -> {len(shown)}')

    # 2) Media under assets/media/edb: keep what the index still points at.
    # The webmate poster of a shown exercise is loaded by slug, not through
    # the demo index, so keep those explicitly.
    referenced = set(shown.values()) | {f'assets/media/edb/{slug}.webp' for slug in keep}
    kept = removed = 0
    for path in glob.glob(os.path.join(ROOT, 'assets/media/edb/*')):
        rel = os.path.relpath(path, ROOT).replace(os.sep, '/')
        if rel in referenced:
            kept += 1
        else:
            os.remove(path)
            removed += 1
    print(f'media: kept {kept}, removed {removed}')

    # 3) Phase frames are named <media id>_<n>.webp; the ids still in use are
    #    the file stems of the media we kept.
    ids = {os.path.splitext(os.path.basename(p))[0] for p in referenced}
    fkept = fgone = 0
    for path in glob.glob(os.path.join(ROOT, 'assets/media/edb_frames/*')):
        stem = os.path.basename(path)
        if re.sub(r'_\d+\.webp$', '', stem) in ids:
            fkept += 1
        else:
            os.remove(path)
            fgone += 1
    print(f'frames: kept {fkept}, removed {fgone}')

    # 4) Line-art folders are named by exercise slug.
    akept = agone = 0
    for path in glob.glob(os.path.join(ROOT, 'assets/art/*')):
        if os.path.isdir(path) and os.path.basename(path) in keep:
            akept += 1
        elif os.path.isdir(path):
            shutil.rmtree(path)
            agone += 1
    print(f'art folders: kept {akept}, removed {agone}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
