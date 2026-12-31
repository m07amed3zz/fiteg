#!/usr/bin/env python3
"""Turn the MIT anatomical map into per-muscle layers the app can tint.

Open-Muscle-Map ships one SVG holding a front and a rear body, with every muscle
region carrying `data-muscle-id`. The app colours muscles the same way it
already colours the old pack: a base drawing plus one white overlay per muscle,
tinted at paint time. So each muscle id is rendered on its own, twice (front and
rear), at a fixed size.

  python3 tools/build_anatomy_map.py
"""
import json, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SVG = os.path.join(ROOT, 'assets/muscle_map/male-muscle-map.svg')
OUT = os.path.join(ROOT, 'assets/muscle_map')
SIZE = 900


def split_bodies(svg):
    """The two <g id="male-front"> / <g id="male-rear"> groups, with their head."""
    head = svg[:svg.index('<g id="male-front"')]
    def group(name):
        start = svg.index(f'<g id="{name}"')
        depth, i = 0, start
        for m in re.finditer(r'</?g\b', svg[start:]):
            depth += 1 if m.group(0) == '<g' else -1
            if depth == 0:
                return svg[start:start + m.end() + 1]
        raise SystemExit(f'unbalanced group {name}')
    return head, group('male-front'), group('male-rear')


def muscle_ids(group):
    return sorted(set(re.findall(r'data-muscle-id="([a-z0-9_]+)"', group)))


def render(svg_text, path, keep=None, tint=None, base=None):
    body = svg_text
    if keep is not None:
        # keep only this muscle: the body silhouette and every other muscle go
        body = re.sub(r'(<g[^>]*id="[^"]*silhouette[^"]*"[^>]*>)',
                      lambda m: m.group(1).replace('>', ' opacity="0">'), body)
        body = re.sub(r'(<g[^>]*data-background="true"[^>]*>)',
                      lambda m: m.group(1).replace('>', ' opacity="0">'), body)
        body = re.sub(r'(<g[^>]*data-muscle-id="([a-z0-9_]+)"[^>]*>)',
                      lambda m: m.group(1) if m.group(2) == keep else
                      m.group(1).replace('>', ' opacity="0">'), body)
    if tint:
        body = body.replace('fill="url(#male-tone', 'fill="#fff" data-ignore="').replace('fill="#9aa0b0"', 'fill="#fff"')
        body = re.sub(r'fill="#[0-9a-fA-F]{6}"', 'fill="#ffffff"', body)
    if base:
        body = re.sub(r'fill="#[0-9a-fA-F]{6}"', f'fill="{base}"', body)
        body = re.sub(r'fill="url\(#[^)]*\)"', f'fill="{base}"', body)
    with open('/tmp/_one.svg', 'w') as f:
        f.write(body)
    subprocess.run([sys.executable, '-c',
                    'import cairosvg,sys;cairosvg.svg2png(url="/tmp/_one.svg",write_to=sys.argv[1],'
                    f'output_width={SIZE},output_height={SIZE},background_color=None)',
                    path], check=True)


BODY = '#B9C2CE'
MUSCLE = '#E2E7EE'
LINE = '#6F7885'


def styled(body):
    """Grey body, lighter muscle plates, one dark line around every shape.

    The source has no strokes at all: separation comes from fill shades only, so
    the look the app needs (a mid grey body, lighter plates, dark outlines) has
    to be added here rather than painted at runtime.
    """
    out = re.sub(r'fill="url\(#[^)]*\)"', f'fill="{MUSCLE}"', body)
    out = re.sub(r'fill="#[0-9a-fA-F]{6}"', f'fill="{MUSCLE}"', out)
    # the silhouette is the body underneath the plates
    out = re.sub(r'(<g[^>]*id="[^"]*silhouette[^"]*"[^>]*>)',
                 lambda m: m.group(1), out)
    start = out.find('silhouette')
    if start != -1:
        head, tail = out[:start], out[start:]
        end = tail.find('</g>')
        tail = tail[:end].replace(MUSCLE, BODY) + tail[end:]
        out = head + tail
    out = out.replace('<path ', f'<path stroke="{LINE}" stroke-width="1.4" stroke-linejoin="round" ')
    return out


def main():
    svg = open(SVG, encoding='utf-8').read()
    head, front, rear = split_bodies(svg)
    os.makedirs(OUT, exist_ok=True)
    meta = {'source': 'Open-Muscle-Map (MIT)', 'size': SIZE, 'views': {}}
    for view, body in (('front', front), ('rear', rear)):
        ids = muscle_ids(body)
        meta['views'][view] = ids
        full = head + styled(body) + '</svg>'
        render(full, os.path.join(OUT, f'{view}_base.png'))
        for mid in ids:
            render(full, os.path.join(OUT, f'{view}_{mid}.png'), keep=mid, tint=True)
        print(view, len(ids), 'muscles')
    json.dump(meta, open(os.path.join(OUT, 'manifest.json'), 'w'), ensure_ascii=False, indent=1)


if __name__ == '__main__':
    main()
