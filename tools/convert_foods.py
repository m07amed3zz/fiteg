"""Converts the delivered food dataset (fiteg-foods.json) into the app's seed
shape. Run from the project root:
    python3 tools/convert_foods.py /downloads/fiteg-foods-177d8c7f.json
Writes assets/seed/foods.json with the same keys the seeder already reads, plus
`image` (asset path or null) and `estimated`.
"""
import json
import os
import sys

src = json.load(open(sys.argv[1], encoding='utf-8'))
out_path = 'assets/seed/foods.json'
old = json.load(open(out_path, encoding='utf-8'))

categories = [{'id': c['id'], 'ar': c['ar'], 'en': c['en'], 'sort': i}
              for i, c in enumerate(src['categories'])]

items = []
for it in src['items']:
    img = f"assets/food_images/{it['id']}.jpg"
    has_image = os.path.exists(img)
    p = it['per_100g']
    items.append({
        'slug': it['id'],
        'ar': it['name_ar'],
        'en': it['name_en'],
        'category': it['category']['id'],
        'kcal': p['kcal'],
        'protein': p['protein_g'],
        'carbs': p['carbs_g'],
        'fat': p['fat_g'],
        'fiber': p.get('fibre_g'),
        'sodium': None,
        'servings': it.get('servings') or [],
        'estimated': bool(it.get('estimated')),
        'source': (it.get('source') or {}).get('type'),
        'ref': (it.get('source') or {}).get('ref'),
        'basis': (it.get('source') or {}).get('basis'),
        'alt': [],
        'image': img if has_image else None,
    })

json.dump({'categories': categories, 'foods': items}, open(out_path, 'w', encoding='utf-8'),
          ensure_ascii=False, indent=1)
print(f'{len(items)} items, {sum(1 for i in items if i["image"])} with an image, '
      f'{sum(1 for i in items if i["estimated"])} estimated')
