import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/ar_num.dart';
import '../../core/db/dao/nutrition_dao.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/motion.dart';
import '../common/number_stepper.dart';
import '../common/ui.dart';
import 'food_emoji.dart';

/// The four meals a food row can be logged into, named the way the app names
/// them in both languages.
const Map<String, (String, String)> kMealSlots = {
  'breakfast': ('الفطور', 'Breakfast'),
  'lunch': ('الغداء', 'Lunch'),
  'dinner': ('العشاء', 'Dinner'),
  'snack': ('وجبات خفيفة', 'Snacks'),
};

/// The meal a new food row belongs to at this hour, so adding from the home
/// screen lands in the right meal without asking.
String mealSlotNow([DateTime? now]) {
  final hour = (now ?? DateTime.now()).hour;
  if (hour < 11) return 'breakfast';
  if (hour < 16) return 'lunch';
  if (hour < 21) return 'dinner';
  return 'snack';
}

class FoodSheet extends ConsumerStatefulWidget {
  const FoodSheet({super.key, required this.slot});
  final String slot;

  @override
  ConsumerState<FoodSheet> createState() => _FoodSheetState();
}

class _FoodSheetState extends ConsumerState<FoodSheet> {
  String _query = '';
  Food? _selected;
  double _gramsValue = 100;


  @override
  void dispose() {
    super.dispose();
  }

  /// The food's own emoji in a soft tile tinted by its category, so a list of
  /// different foods reads as one set and each row still says what it is.
  Widget _thumb(Food f, ColorScheme scheme) {
    final tint = categoryTint(f.category ?? '');
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: scheme.brightness == Brightness.dark ? 0.22 : 0.14),
        borderRadius: BorderRadius.circular(Radii.chip),
        border: Border.all(color: tint.withValues(alpha: 0.30)),
      ),
      child: Text(
        foodEmoji(nameAr: f.nameAr, nameEn: f.nameEn, category: f.category ?? ''),
        style: const TextStyle(fontSize: 22, height: 1, fontFamily: 'FitEGEmoji'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final isArabic = ref.watch(settingsProvider).locale == 'ar';
    final results = ref.watch(foodSearchProvider(_query));

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.page, Insets.l, Insets.page, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('أضف لـ${kMealSlots[widget.slot]!.$1}', style: text.titleLarge),
                  const SizedBox(height: Insets.s),
                  TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: const InputDecoration(hintText: 'ابحث عن أكل…', prefixIcon: Icon(LucideIcons.search, size: 18)),
                  ),
                ],
              ),
            ),
            if (_selected != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(Insets.page, 0, Insets.page, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(_selected!.name(isArabic), style: text.titleSmall)),
                        SizedBox(
                          width: 150,
                          child: NumberStepper(
                            label: 'الكمية',
                            unit: 'جم',
                            value: _gramsValue,
                            step: 10,
                            min: 10,
                            max: 2000,
                            onChanged: (v) => setState(() => _gramsValue = v),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GlowButton(
                          label: 'سجّل',
                          expand: false,
                          onPressed: () {
                            Navigator.of(context).pop((_selected!.id, _gramsValue));
                          },
                        ),
                      ],
                    ),
                    FutureBuilder<List<FoodServing>>(
                      future: ref.read(nutritionDaoProvider).servings(_selected!.id),
                      builder: (context, snap) {
                        final servings = snap.data ?? const <FoodServing>[];
                        if (servings.isEmpty) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final s in servings)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 6),
                                    child: GestureDetector(
                                      onTap: () => setState(() => _gramsValue = s.grams.toDouble()),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: scheme.surfaceContainerHigh,
                                          borderRadius: BorderRadius.circular(Radii.pill),
                                          border: Border.all(color: scheme.outline),
                                        ),
                                        child: Text('${s.label} · ${s.grams.toStringAsFixed(0)} جم',
                                            style: text.labelSmall?.copyWith(letterSpacing: 0, color: scheme.onSurfaceVariant)),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: results.when(
                data: (foods) => ListView.builder(
                  itemCount: foods.length,
                  itemBuilder: (context, i) {
                    final f = foods[i];
                    return ListTile(
                      dense: true,
                      leading: _thumb(f, scheme),
                      title: Row(
                        children: [
                          Flexible(child: Text(f.name(isArabic), style: text.titleSmall, overflow: TextOverflow.ellipsis)),
                          if (f.isEstimated) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: Brand.sage.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(Radii.pill),
                              ),
                              child: Text(isArabic ? 'تقديري' : 'estimated',
                                  style: text.labelSmall?.copyWith(letterSpacing: 0, fontSize: 10, color: Brand.sage)),
                            ),
                          ],
                        ],
                      ),
                      subtitle: Text(
                        isArabic
                            ? '${numText(f.kcal)} سعرة · ${numText(f.protein)} بروتين / ${numText(100)} جم'
                            : '${f.kcal.toStringAsFixed(0)} kcal · ${f.protein.toStringAsFixed(0)} protein / 100 g',
                        style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      onTap: () => setState(() {
                        _selected = f;
                        _gramsValue = (f.servingGrams ?? 100).toDouble();
                      }),
                    );
                  },
                ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => const Center(child: Text('—')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
