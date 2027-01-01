import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'food_emoji.dart';
import 'photo_food_screen.dart';

import '../../core/db/dao/nutrition_dao.dart';
import '../../core/db/dao/profile_dao.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/motion.dart';
import '../common/ui.dart';
import '../common/number_stepper.dart';
import '../../core/format/ar_num.dart';

const Map<String, (String, String)> _slots = {
  'breakfast': ('الفطور', 'Breakfast'),
  'lunch': ('الغداء', 'Lunch'),
  'dinner': ('العشاء', 'Dinner'),
  'snack': ('وجبات خفيفة', 'Snacks'),
};

/// Daily nutrition: what was eaten, what it adds up to, and adding food.
class NutritionScreen extends ConsumerStatefulWidget {
  const NutritionScreen({super.key});

  @override
  ConsumerState<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends ConsumerState<NutritionScreen> {
  /// Which day is on screen. Only today can be logged to; earlier days are
  /// read-only, which is stated rather than silently writing to today.
  // Kept at midnight: a time-of-day made "yesterday + 1 day" look like it was
  // after today, so the forward arrow did nothing.
  DateTime _day = _today();
  Timer? _midnight;
  DateTime _dayStamp = _today();

  @override
  void initState() {
    super.initState();
    // A screen left open across midnight must move to the new day instead of
    // turning into a read-only view of yesterday.
    _midnight = Timer.periodic(const Duration(minutes: 1), (_) {
      final today = _today();
      if (today == _dayStamp) return;
      final wasToday = _day == _dayStamp;
      _dayStamp = today;
      if (mounted && wasToday) setState(() => _day = today);
    });
  }

  @override
  void dispose() {
    _midnight?.cancel();
    super.dispose();
  }

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  bool get _isToday => _day == _today();

  void _shift(int days) {
    final next = _day.add(Duration(days: days));
    if (next.isAfter(_today())) return;
    setState(() => _day = next);
  }

  Future<void> _addFood(BuildContext context, WidgetRef ref, String slot) async {
    final arabic = ref.read(settingsProvider).locale == 'ar';
    // Two ways in, one way out: both paths end at the same confirm sheet and
    // the same logged row.
    final viaCamera = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(LucideIcons.camera),
              title: Text(arabic ? 'عدّ بالكاميرا' : 'Count with the camera'),
              onTap: () => Navigator.of(ctx).pop(true),
            ),
            ListTile(
              leading: const Icon(LucideIcons.search),
              title: Text(arabic ? 'أضف يدوي' : 'Add manually'),
              onTap: () => Navigator.of(ctx).pop(false),
            ),
            const SizedBox(height: Insets.s),
          ],
        ),
      ),
    );
    if (viaCamera == null) return;
    if (!context.mounted) return;
    final sheetTheme = Theme.of(context);
    (String, double)? picked;
    if (viaCamera) {
      final navigator = Navigator.of(context);
      picked = await navigator.push<(String, double)>(
        MaterialPageRoute(builder: (routeContext) => PhotoFoodScreen(
          onPickManually: () => Navigator.of(routeContext).pop(null),
          mealSlot: slot,
          mealLabel: _slots[slot]?.$1 ?? slot,
        )),
      );
      if (picked == null) {
        // The camera path failed or the user backed out: land on manual search
        // rather than leaving them with nothing.
        if (!context.mounted) return;
        picked = await showModalBottomSheet<(String, double)>(
          context: context,
          isScrollControlled: true,
          backgroundColor: sheetTheme.colorScheme.surface,
          builder: (_) => _FoodSheet(slot: slot),
        );
      }
    } else {
      picked = await showModalBottomSheet<(String, double)>(
        context: context,
        isScrollControlled: true,
        backgroundColor: sheetTheme.colorScheme.surface,
        builder: (_) => _FoodSheet(slot: slot),
      );
    }
    if (picked == null) return;
    await ref.read(nutritionDaoProvider).logFood(foodId: picked.$1, grams: picked.$2, mealSlot: slot);
    ref.invalidate(todayNutritionProvider);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final day = ref.watch(_isToday ? todayNutritionProvider : nutritionDayProvider(_day));
    final totals = day.asData?.value ?? const DayTotals();
    final target = ref.watch(targetsProvider).asData?.value.kcal ?? Targets.fallback.kcal;
    final progress = (totals.kcal / target).clamp(0.0, 1.0);

    return AppBackground(
scene: true,
child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Insets.page, Insets.l, Insets.page, 100),
            children: [
              Reveal(child: Text('التغذية', style: text.displaySmall)),
              const SizedBox(height: Insets.s),
              Reveal(
                child: Row(
                  children: [
                    // Date and "previous" travel together on the right; "next"
                    // and "today" sit on the far left. No Expanded on the date,
                    // or it eats the space and pushes both arrows to one end.
                    Text(
                      _isToday ? 'اليوم · ${_dateLabel(_day)}' : _dateLabel(_day),
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      maxLines: 1,
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'اليوم السابق',
                      onPressed: () => _shift(-1),
                      icon: const Icon(LucideIcons.chevronRight, size: 20),
                    ),
                    const Expanded(child: SizedBox.shrink()),
                    if (!_isToday)
                      TextButton(
                        style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                        onPressed: () => setState(() => _day = _today()),
                        child: Text('النهارده', style: text.labelLarge?.copyWith(color: scheme.primary)),
                      ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'اليوم التالي',
                      onPressed: _isToday ? null : () => _shift(1),
                      icon: const Icon(LucideIcons.chevronLeft, size: 20),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Insets.s),
              Reveal(
                delay: 20,
                child: _DayStrip(
                  day: _day,
                  onPick: (DateTime d) => setState(() => _day = d),
                  dateLabel: _dateLabel,
                ),
              ),
              const SizedBox(height: Insets.l),
              Reveal(
                delay: 40,
                child: AppCard(
                  glow: true,
                  gradient: Brand.heroGradient,
                  padding: const EdgeInsets.all(Insets.xl),
                  child: Row(
                    children: [
                      ProgressRing(
                        value: progress,
                        size: 128,
                        stroke: 13,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CountUp(value: totals.kcal, style: text.headlineSmall?.copyWith(color: Brand.cream)),
                            MicroLabel('من ${numText(target)} سعرة', color: Brand.cream.withValues(alpha: 0.72)),
                          ],
                        ),
                      ),
                      const SizedBox(width: Insets.xl),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _macroLine('بروتين', totals.protein, Brand.amber, text, scheme),
                            const SizedBox(height: 8),
                            _macroLine('كارب', totals.carbs, Brand.sage, text, scheme),
                            const SizedBox(height: 8),
                            _macroLine('دهون', totals.fat, Brand.amberDeep, text, scheme),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Insets.xl),
              for (final slot in _slots.keys) ...[
                Row(
                  children: [
                    Expanded(child: SectionHeader(title: _slots[slot]!.$1)),
                    if (_isToday)
                    TextButton.icon(
                      onPressed: () => _addFood(context, ref, slot),
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: const Text('أضف'),
                    ),
                  ],
                ),
                if (totals.entries.where((e) => e.mealSlot == slot).isEmpty)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: Insets.m),
                    padding: const EdgeInsets.symmetric(horizontal: Insets.l, vertical: Insets.m),
                    decoration: BoxDecoration(
                      // The meal rows sit on the moving scene, so the empty
                      // state needs the same surface the filled rows get.
                      color: scheme.surface.withValues(alpha: scheme.brightness == Brightness.dark ? 0.66 : 0.80),
                      borderRadius: BorderRadius.circular(Radii.field),
                      border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      _isToday ? 'لا يوجد شيء مسجل بعد' : 'لا يوجد شيء مسجل في هذا اليوم',
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  )
                else ...[
                  for (final e in totals.entries.where((e) => e.mealSlot == slot))
                    Padding(
                      padding: const EdgeInsets.only(bottom: Insets.s),
                      child: AppCard(
                        padding: const EdgeInsets.symmetric(horizontal: Insets.l, vertical: Insets.m),
                        child: Row(
                          children: [
                            Expanded(child: Text(e.nameAr, style: text.titleSmall)),
                            Text('${e.grams.toStringAsFixed(0)} جم', style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                            const SizedBox(width: 12),
                            Text('${numText(e.kcal)} سعرة', style: text.labelMedium),
                            const SizedBox(width: Insets.m),
                            Container(width: 1, height: 22, color: scheme.outlineVariant),
                            const SizedBox(width: 2),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'حذف',
                              onPressed: () async {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('حذف هذا الطعام؟'),
                                    content: Text(e.nameAr),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('إلغاء')),
                                      PressScale(child: FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('حذف'))),
                                    ],
                                  ),
                                );
                                if (ok != true) return;
                                await ref.read(nutritionDaoProvider).deleteEntry(e.id);
                                ref.invalidate(todayNutritionProvider);
                              },
                              icon: Icon(LucideIcons.trash2, size: 16, color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 2, bottom: 2),
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        'إجمالي ${_slots[slot]!.$1}: ${numText(totals.entries.where((e) => e.mealSlot == slot).fold<double>(0, (a, e) => a + e.kcal))} سعرة',
                        style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: 0),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: Insets.m),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _macroLine(String label, double value, Color color, TextTheme text, ColorScheme scheme) {
    return Row(
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Text(label, style: text.labelMedium?.copyWith(color: Brand.cream)),
        const Spacer(),
        Text('${numText(value)} جم', style: text.labelMedium?.copyWith(color: Brand.cream.withValues(alpha: 0.75))),
      ],
    );
  }
}

class _FoodSheet extends ConsumerStatefulWidget {
  const _FoodSheet({required this.slot});
  final String slot;

  @override
  ConsumerState<_FoodSheet> createState() => _FoodSheetState();
}

class _FoodSheetState extends ConsumerState<_FoodSheet> {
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
                  Text('أضف لـ${_slots[widget.slot]!.$1}', style: text.titleLarge),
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

String _dateLabel(DateTime day) {
  const months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];
  return '${numText(day.day)} ${months[day.month - 1]} ${numText(day.year)}';
}

/// The last two weeks as plain chips: "اليوم", "أمس", then the date itself, so
/// reaching any day is one tap on a labelled button rather than a hidden
/// gesture, and the arrows stay for stepping day by day.
class _DayStrip extends StatelessWidget {
  const _DayStrip({required this.day, required this.onPick, required this.dateLabel});

  final DateTime day;
  final ValueChanged<DateTime> onPick;
  final String Function(DateTime) dateLabel;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = <DateTime>[for (int i = 0; i < 14; i++) today.subtract(Duration(days: i))];
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: days.length,
        separatorBuilder: (BuildContext context, int index) => const SizedBox(width: 8),
        itemBuilder: (BuildContext context, int i) {
          final DateTime d = days[i];
          final bool selected = d.year == day.year && d.month == day.month && d.day == day.day;
          final String label = i == 0
              ? 'اليوم'
              : i == 1
                  ? 'أمس'
                  : dateLabel(d).split(' ').take(2).join(' ');
          return ChoiceChip(
            label: Text(
              label,
              style: text.labelMedium?.copyWith(
                letterSpacing: 0,
                color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
            selected: selected,
            showCheckmark: false,
            selectedColor: scheme.primary,
            backgroundColor: scheme.surfaceContainerHighest,
            side: BorderSide.none,
            visualDensity: VisualDensity.compact,
            onSelected: (_) => onPick(d),
          );
        },
      ),
    );
  }
}
