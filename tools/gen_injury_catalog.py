#!/usr/bin/env python3
"""Write lib/core/plan/injury_catalog.dart from assets/seed/injuries.json.

The injury question, the warning on an exercise and the injury screen all read
one list. Keeping a generated Dart copy means the warning can be answered
synchronously inside a widget, and the test that regenerates this file catches
the day the two drift apart.

    python3 tools/gen_injury_catalog.py
"""
import json

SEED = 'assets/seed/injuries.json'
OUT = 'lib/core/plan/injury_catalog.dart'

# The fourteen the questionnaire offers, in the order it shows them, with the
# one-line hint under each. Every code is a slug in injuries.json.
QUESTION = [
    ('low_back_strain', 'أسفل الظهر', 'نتجنب الانحناء المحوري'),
    ('rotator_cuff', 'الكتف', 'نتجنب الضغط فوق الرأس والغطس'),
    ('knee_oa', 'الركبة', 'نتجنب القفز والطعنات'),
    ('acl', 'أربطة الركبة (ACL)', 'نتجنب الالتفاف والطعنات'),
    ('patellar', 'مقدمة الركبة', 'نتجنب الانحناء العميق'),
    ('hamstring_strain', 'الفخذ الخلفي', 'نتجنب الشد الكامل والرفعات'),
    ('groin_strain', 'المنطقة الداخلية / الحوض', 'نتجنب فتح الرجلين تحت حمل'),
    ('ankle_sprain', 'الكاحل', 'نتجنب القفز والحركات الجانبية'),
    ('achilles', 'وتر أكيلس', 'نتجنب القفز والسمانة'),
    ('plantar', 'لفافة القدم', 'نتجنب القفز والجري'),
    ('tennis_elbow', 'كوع التنس', 'نتجنب القبضة الثقيلة'),
    ('golfers_elbow', 'كوع الجولف', 'نتجنب القبضة وثني الرسغ'),
    ('carpal_tunnel', 'الرسغ', 'نتجنب الاتكاء على الكف'),
    ('cervical_disc', 'الرقبة', 'نتجنب الرفع بالكتف والضغط الخلفي'),
]

# The three codes the first-run questions used before the list widened. An
# answer he already gave keeps working, and it names a real injury.
LEGACY = [('back', 'low_back_strain'), ('shoulder', 'rotator_cuff'), ('knee', 'knee_oa')]


def main() -> None:
    data = json.load(open(SEED, encoding='utf-8'))
    by_slug = {i['slug']: i for i in data['injuries']}
    for code, _, _ in QUESTION:
        assert code in by_slug, f'{code} is not in {SEED}'

    lines = [
        '// GENERATED from assets/seed/injuries.json by tools/gen_injury_catalog.py.',
        '// Do not edit by hand: change the JSON and run the script.',
        '',
        '/// The exercises each injury keeps away from, by injury slug.',
        'const Map<String, Set<String>> kInjuryAvoid = <String, Set<String>>{',
    ]
    for slug in sorted(by_slug):
        avoid = ', '.join(f"'{s}'" for s in by_slug[slug]['avoid'])
        lines.append(f"  '{slug}': <String>{{{avoid}}},")
    lines += ['};', '', '/// The name of each injury in the two languages.', 'const Map<String, String> kInjuryLabelAr = <String, String>{']
    for slug in sorted(by_slug):
        lines.append(f"  '{slug}': '{by_slug[slug]['ar']}',")
    lines += ['};', '', 'const Map<String, String> kInjuryLabelEn = <String, String>{']
    for slug in sorted(by_slug):
        en = by_slug[slug]['en'].replace("'", "\\'")
        lines.append(f"  '{slug}': '{en}',")
    lines += ['};', '', '/// The codes the first-run questions used before the list widened.', 'const Map<String, String> kLegacyInjuryCodes = <String, String>{']
    for old, new in LEGACY:
        lines.append(f"  '{old}': '{new}',")
    lines += ['};', '', '/// What the injury question offers: slug, Arabic label, the hint under it.', 'const List<(String, String, String)> kInjuryQuestion = <(String, String, String)>[']
    for code, ar, hint in QUESTION:
        lines.append(f"  ('{code}', '{ar}', '{hint}'),")
    lines += ['];', '']
    open(OUT, 'w', encoding='utf-8').write('\n'.join(lines))
    print(f'wrote {OUT}: {len(by_slug)} injuries, {len(QUESTION)} in the question')


if __name__ == '__main__':
    main()
