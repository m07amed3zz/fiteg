import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/dao/activity_dao.dart';
import '../../core/db/dao/sleep_dao.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/ui.dart';
import 'sleep_screen.dart';
import 'walk_screen.dart';

/// The day the progress page is looking at. Every card below reads this one
/// date, so the whole page moves together when he picks a day.
class ProgressDay extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  void set(DateTime day) => state = DateTime(day.year, day.month, day.day);
}

final progressDayProvider = NotifierProvider<ProgressDay, DateTime>(ProgressDay.new);

/// Training for one day: sessions, sets, volume and time.
final trainingDayProvider = FutureProvider.family<({int sessions, int sets, double volume, int minutes}), DateTime>(
  (ref, day) => ref.watch(sessionDaoProvider).daySummary(day),
);

/// Water for one day, in glasses (250 ml each).
final waterDayProvider = FutureProvider.family<double, DateTime>(
  (ref, day) => ref.watch(waterDaoProvider).forDay(day),
);

/// A summary of everything logged that day, one card each, all opening the
/// screen that owns the number.
class ProgressSummary extends ConsumerWidget {
  const ProgressSummary({super.key});

  static const List<String> _months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final day = ref.watch(progressDayProvider);
    final isToday = _sameDay(day, DateTime.now());

    final nutrition = ref.watch(nutritionDayProvider(day)).asData?.value;
    final water = ref.watch(waterDayProvider(day)).asData?.value ?? 0;
    final training = ref.watch(trainingDayProvider(day)).asData?.value;
    final sleep = ref.watch(sleepNightsProvider).asData?.value ?? const <SleepNight>[];
    final activity = ref.watch(activityDaysProvider).asData?.value ?? const <ActivityDay>[];

    final night = sleep.where((n) => n.dateKey == SleepDao.keyFor(day)).firstOrNull;
    final walk = activity.where((d) => d.dateKey == ActivityDao.keyFor(day)).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The day strip: the same fourteen days the nutrition screen offers, so
        // one gesture moves both screens.
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            reverse: true,
            itemCount: 14,
            separatorBuilder: (_, __) => const SizedBox(width: Insets.s),
            itemBuilder: (context, i) {
              final d = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day)
                  .subtract(Duration(days: i));
              final selected = _sameDay(d, day);
              final label = i == 0 ? 'اليوم' : (i == 1 ? 'أمس' : '${d.day} ${_months[d.month - 1]}');
              return ChoiceChip(
                label: Text(label),
                selected: selected,
                onSelected: (_) => ref.read(progressDayProvider.notifier).set(d),
                labelStyle: text.bodySmall?.copyWith(
                  color: selected ? Brand.ink : scheme.onSurface,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
                selectedColor: Brand.amber,
                backgroundColor: scheme.onSurface.withValues(alpha: 0.06),
                side: BorderSide(color: scheme.onSurface.withValues(alpha: 0.12)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.pill)),
              );
            },
          ),
        ),
        const SizedBox(height: Insets.m),
        _DayHeader(
          day: day,
          months: _months,
          canBack: day.isAfter(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day)
              .subtract(const Duration(days: 13))),
          canForward: !isToday,
          onBack: () => ref.read(progressDayProvider.notifier).set(day.subtract(const Duration(days: 1))),
          onForward: () => ref.read(progressDayProvider.notifier).set(day.add(const Duration(days: 1))),
        ),
        const SizedBox(height: Insets.s),
        _Card(
          icon: LucideIcons.utensils,
          title: 'التغذية',
          onTap: null,
          lines: nutrition == null || nutrition.isEmpty
              ? const ['مفيش أكل مسجل في اليوم ده.']
              : [
                  '${nutrition.kcal.toStringAsFixed(0)} سعرة · ${nutrition.protein.toStringAsFixed(0)} بروتين · '
                      '${nutrition.carbs.toStringAsFixed(0)} كارب · ${nutrition.fat.toStringAsFixed(0)} دهون',
                  'المية: ${water.toStringAsFixed(0)} كوب (${(water * 250 / 1000).toStringAsFixed(2)} لتر)',
                ],
        ),
        const SizedBox(height: Insets.s),
        _Card(
          icon: LucideIcons.dumbbell,
          title: 'التمرين',
          lines: training == null || training.sessions == 0
              ? const ['مفيش جلسات مسجلة في اليوم ده.']
              : [
                  '${training.sessions} جلسة · ${training.sets} مجموعة · ${training.volume.toStringAsFixed(0)} كجم',
                  'مدة التمرين: ${training.minutes} دقيقة',
                ],
        ),
        const SizedBox(height: Insets.s),
        _Card(
          icon: LucideIcons.timer,
          title: 'النوم',
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SleepScreen())),
          lines: night == null || night.sleepMin == 0
              ? const ['مفيش ليلة مسجلة لليوم ده — وصّل Health Connect أو سجّلها بإيدك.']
              : [
                  '${night.sleepMin ~/ 60} س ${(night.sleepMin % 60).toString().padLeft(2, '0')} د · كفاءة ${night.efficiency ?? 0}%',
                  'من ${_clock(night.bedtime)} لـ${_clock(night.wakeTime)}',
                ],
        ),
        const SizedBox(height: Insets.s),
        _Card(
          icon: LucideIcons.personStanding,
          title: 'المشي والجري',
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WalkScreen())),
          lines: walk == null || walk.steps == 0
              ? const ['مفيش خطوات مسجلة لليوم ده.']
              : [
                  '${walk.steps} خطوة · ${(walk.distanceM / 1000).toStringAsFixed(1)} كم (تقديري)',
                  'وقت نشط ${walk.activeMin} د · ${walk.kcal} سعرة',
                ],
        ),
        const SizedBox(height: Insets.s),
        _Card(
          icon: LucideIcons.gauge,
          title: 'الوزن والقياسات',
          lines: const ['مفيش قياسات مسجلة لسه. الوزن الحالي في الملف الشخصي.'],
        ),
      ],
    );
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  static String _clock(DateTime? t) => t == null ? '—' : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class _Card extends StatelessWidget {
  const _Card({required this.icon, required this.title, required this.lines, this.onTap});
  final IconData icon;
  final String title;
  final List<String> lines;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Insets.m),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(icon: icon, color: scheme.primary, size: 38),
          const SizedBox(width: Insets.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleSmall),
                for (final line in lines)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(line, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ),
              ],
            ),
          ),
          if (onTap != null) Icon(LucideIcons.chevronLeft, size: 18, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}


/// The day the page is showing, with a step back and a step forward.
///
/// The arrow nudges the way it will move the page, and stops (greyed, no tap)
/// at the oldest day there is. The chosen day lives in a provider, so leaving
/// the page and coming back lands on the same day.
class _DayHeader extends StatefulWidget {
  const _DayHeader({
    required this.day,
    required this.months,
    required this.canBack,
    required this.canForward,
    required this.onBack,
    required this.onForward,
  });

  final DateTime day;
  final List<String> months;
  final bool canBack;
  final bool canForward;
  final VoidCallback onBack;
  final VoidCallback onForward;

  @override
  State<_DayHeader> createState() => _DayHeaderState();
}

class _DayHeaderState extends State<_DayHeader> {
  bool _nudgingBack = false;
  bool _nudgingForward = false;

  Future<void> _tap({required bool back}) async {
    setState(() => back ? _nudgingBack = true : _nudgingForward = true);
    await Future<void>.delayed(const Duration(milliseconds: 110));
    if (!mounted) return;
    setState(() => back ? _nudgingBack = false : _nudgingForward = false);
    back ? widget.onBack() : widget.onForward();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final today = DateTime.now();
    final isToday = widget.day.year == today.year && widget.day.month == today.month && widget.day.day == today.day;
    final label = isToday
        ? 'النهارده · ${widget.day.day} ${widget.months[widget.day.month - 1]}'
        : '${widget.day.day} ${widget.months[widget.day.month - 1]} ${widget.day.year}';

    Widget arrow({required IconData icon, required bool enabled, required bool nudging, required VoidCallback onTap}) {
      final color = enabled ? scheme.onSurface : scheme.onSurface.withValues(alpha: 0.25);
      return AnimatedSlide(
        offset: nudging ? const Offset(0.25, 0) : Offset.zero,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: IconButton(
          onPressed: enabled ? onTap : null,
          icon: Icon(icon, size: 22, color: color),
        ),
      );
    }

    return Row(
      children: [
        arrow(
          icon: LucideIcons.chevronRight,
          enabled: widget.canBack,
          nudging: _nudgingBack,
          onTap: () => _tap(back: true),
        ),
        Expanded(
          child: Column(
            children: [
              Text(label, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700), textAlign: TextAlign.center),
              Text(isToday ? 'ملخص النهارده' : 'ملخص اليوم', style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ),
        ),
        arrow(
          icon: LucideIcons.chevronLeft,
          enabled: widget.canForward,
          nudging: _nudgingForward,
          onTap: () => _tap(back: false),
        ),
      ],
    );
  }
}
