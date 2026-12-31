#!/usr/bin/env python3
"""Compare our targeted muscles with a public library's, exercise by exercise.

The ExerciseDB OSS API answers 25 records per call and ignores the cursor, so
it cannot be walked to its 1500 entries. The free-exercise-db dataset (897
exercises, public domain) carries the same three facts — name, primary muscles,
secondary muscles, equipment — and is used as the reference until the ExerciseDB
catalogue can be downloaded whole.

Output: data/muscle_audit.csv and a printed summary. Nothing is changed.
"""
import csv, difflib, json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REF = os.path.join(ROOT, '.free_exercise_db.json')
OUT = os.path.join(ROOT, 'data/muscle_audit.csv')

# their muscle names -> our codes
THEIRS = {
    'chest': 'chest', 'lats': 'lats', 'middle back': 'upper_back', 'lower back': 'lower_back',
    'traps': 'traps', 'neck': 'traps', 'shoulders': 'shoulders_front', 'biceps': 'biceps',
    'triceps': 'triceps', 'forearms': 'forearms', 'abdominals': 'abs', 'obliques': 'obliques',
    'quadriceps': 'quads', 'hamstrings': 'hamstrings', 'glutes': 'glutes', 'calves': 'calves',
    'adductors': 'adductors', 'abductors': 'abductors',
}


PATTERNS = ['press', 'row', 'curl', 'squat', 'deadlift', 'fly', 'raise', 'extension', 'plank',
            'lunge', 'pull', 'push', 'crunch', 'dip', 'shrug', 'calf', 'hip', 'jump', 'run',
            'walk', 'stretch', 'twist', 'swing', 'clean', 'snatch', 'bridge', 'hold', 'carry']
EQUIP = {'barbell': 'barbell', 'dumbbell': 'dumbbell', 'cable': 'cable', 'machine': 'machine',
         'bodyweight': 'body only', 'bands': 'bands', 'kettlebell': 'kettlebells',
         'e-z curl bar': 'e-z curl bar'}


def norm(s):
    return re.sub(r'[^a-z0-9]+', ' ', (s or '').lower()).strip()


SYNONYMS = {
    'pushup': 'push up', 'pushups': 'push up', 'situp': 'sit up', 'situps': 'sit up',
    'pullup': 'pull up', 'pullups': 'pull up', 'chinup': 'chin up', 'chinups': 'chin up',
    'kettlebells': 'kettlebell', 'bands': 'band', 'dbs': 'dumbbell', 'db': 'dumbbell',
    'bb': 'barbell', 'one arm': 'single arm', 'single arm': 'single arm',
    'ez bar': 'e z curl bar', 'ezcurl bar': 'e z curl bar', 'e z bar': 'e z curl bar',
    'close grip': 'close grip', 'wide grip': 'wide grip', 'bodyweight': 'body only',
    'machines': 'machine', 'cables': 'cable', 'stretch': 'stretch',
}


def synonyms(text):
    t = norm(text)
    for a, b in SYNONYMS.items():
        t = re.sub(r'\b' + re.escape(a) + r'\b', b, t)
    return re.sub(r'\s+', ' ', t).strip()


def patterns(text):
    t = norm(text)
    return {p for p in PATTERNS if p in t}


def main():
    ours = json.load(open(os.path.join(ROOT, 'assets/seed/exercises.json')))['exercises']
    ref = json.load(open(REF))
    by_name = {}
    for r in ref:
        by_name.setdefault(norm(r['name']), r)
    names = list(by_name)

    rows = []
    exact = fuzzy = 0
    for e in ours:
        key = norm(e.get('en'))
        match, how = by_name.get(key), 'exact'
        if match is None:
            # widen: same movement word, similar name, same equipment and muscle
            ours_pat = patterns(e.get('en'))
            ours_equip = EQUIP.get((e.get('equipment') or '').lower(), (e.get('equipment') or '').lower())
            best, best_score = None, 0.0
            for cand in ref:
                sim = difflib.SequenceMatcher(None, key, norm(cand['name'])).ratio()
                if sim < 0.7:
                    continue
                score = sim
                if patterns(cand['name']) & ours_pat:
                    score += 0.15
                if (cand.get('equipment') or '').lower() == ours_equip:
                    score += 0.10
                if any(THEIRS.get(m.lower()) == e['primary'] for m in (cand.get('primaryMuscles') or [])):
                    score += 0.10
                if score > best_score:
                    best, best_score = cand, score
            if best is not None and best_score >= 0.92:
                match, how = best, 'wide'
            elif best is not None and best_score >= 0.80:
                match, how = best, 'review'
            else:
                # last pass: synonyms, then require the movement and the muscle
                key2 = synonyms(e.get('en'))
                for cand in ref:
                    if not (patterns(cand['name']) & ours_pat):
                        continue
                    if not any(THEIRS.get(m.lower()) == e['primary'] for m in (cand.get('primaryMuscles') or [])):
                        continue
                    sim = difflib.SequenceMatcher(None, key2, synonyms(cand['name'])).ratio()
                    if sim >= 0.62:
                        match, how = cand, 'synonym'
                        break
        theirs_p = [THEIRS[m.lower()] for m in (match.get('primaryMuscles') or []) if m.lower() in THEIRS] if match else []
        theirs_s = [THEIRS[m.lower()] for m in (match.get('secondaryMuscles') or []) if m.lower() in THEIRS] if match else []
        ours_s = e.get('secondary') or []
        if match is None:
            verdict = 'no_match'
        elif how == 'review':
            verdict = 'needs_review'
        elif theirs_p and theirs_p[0] == e['primary']:
            verdict = 'primary_ok' if set(ours_s) & set(theirs_s) or not theirs_s else 'secondary_diff'
        elif theirs_p:
            verdict = 'primary_diff'
        else:
            verdict = 'their_muscles_unknown'
        if match is not None:
            if how == 'exact': exact += 1
            elif how in ('fuzzy', 'synonym'): fuzzy += 1
        rows.append({
            'num': '', 'slug': e['slug'], 'ar': e['ar'], 'en': e['en'],
            'ours_primary': e['primary'], 'ours_secondary': ' '.join(ours_s),
            'theirs_primary': ' '.join(theirs_p), 'theirs_secondary': ' '.join(theirs_s),
            'matched_by': how if match else '', 'verdict': verdict,
        })

    # the review numbering is the one the review sheet uses
    idx = {r['slug']: r['رقم'] for r in csv.DictReader(open(os.path.join(ROOT, 'data/image_index.csv'), encoding='utf-8-sig'))}
    for r in rows:
        r['num'] = idx.get(r['slug'], '')

    order = {'primary_diff': 0, 'needs_review': 1, 'secondary_diff': 2, 'no_match': 3, 'their_muscles_unknown': 4, 'primary_ok': 5}
    rows.sort(key=lambda r: (order[r['verdict']], int(r['num']) if r['num'].isdigit() else 999))
    with open(OUT, 'w', newline='', encoding='utf-8') as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
        w.writeheader()
        w.writerows(rows)

    counts = {}
    for r in rows:
        counts[r['verdict']] = counts.get(r['verdict'], 0) + 1
    print('reference: free-exercise-db,', len(ref), 'exercises')
    print('matched:', exact, 'exact,', fuzzy, 'fuzzy')
    for k, v in sorted(counts.items(), key=lambda kv: order[kv[0]]):
        print(f'  {k:<22} {v}')
    print('csv ->', OUT)


if __name__ == '__main__':
    main()
