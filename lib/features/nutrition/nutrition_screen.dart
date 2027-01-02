import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'add_food_flow.dart';
import 'food_emoji.dart';
import 'food_sheet.dart';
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
    // the same logged row. The adding itself lives in add_food_flow so the home
    // screen's two buttons run exactly the same code.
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
    await addFoodToSlot(context, ref, slot: slot, camera: viaCamera);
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
              for (final slot in kMealSlots.keys) ...[
                Row(
                  children: [
                    Expanded(child: SectionHeader(title: kMealSlots[slot]!.$1)),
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
                        'إجمالي ${kMealSlots[slot]!.$1}: ${numText(totals.entries.where((e) => e.mealSlot == slot).fold<double>(0, (a, e) => a + e.kcal))} سعرة',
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
