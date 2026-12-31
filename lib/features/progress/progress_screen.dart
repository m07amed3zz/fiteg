import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/ar_num.dart';
import '../../core/db/dao/activity_dao.dart';
import '../../core/db/dao/sleep_dao.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/motion.dart';
import '../common/ui.dart';
import 'progress_summary.dart';
import 'sleep_screen.dart';
import 'walk_screen.dart';

/// Training progress: weekly volume, personal records and recent sessions.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final weekly = ref.watch(weeklyVolumeProvider);
    final water = ref.watch(waterProvider).asData?.value ?? 0;
    final waterGoal = ref.watch(waterTargetProvider).asData?.value ?? 11;
    final recent = ref.watch(recentSessionsProvider);

    return AppBackground(
scene: true,
child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Insets.page, Insets.l, Insets.page, 100),
            children: [
              Reveal(child: Text('التقدم', style: text.displaySmall)),
              const SizedBox(height: Insets.m),
              const Reveal(delay: 10, child: ProgressSummary()),
              const SizedBox(height: Insets.s),
              // The day's water, next to the training numbers: same source the
              // home card writes to.
              Reveal(
                delay: 20,
                child: Row(
                  children: [
                    Icon(LucideIcons.droplet, size: 16, color: const Color(0xFF6BB7E8)),
                    const SizedBox(width: 6),
                    Text(
                      'المية النهارده: ${numText(water)} من ${numText(waterGoal)} كوب (${((water * 250) / 1000).toStringAsFixed(2)} لتر)',
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Insets.m),
              Reveal(
                delay: 30,
                child: Consumer(
                  builder: (context, ref, _) {
                    final nights = ref.watch(sleepNightsProvider).asData?.value ?? const <SleepNight>[];
                    final last = nights.isEmpty ? null : nights.last;
                    return AppCard(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const SleepScreen()),
                      ),
                      padding: const EdgeInsets.all(Insets.l),
                      child: Row(
                        children: [
                          IconBadge(icon: LucideIcons.timer, color: scheme.primary),
                          const SizedBox(width: Insets.m),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('النوم', style: text.titleSmall),
                                Text(
                                  last == null
                                      ? 'لسه مفيش ليالي مسجلة'
                                      : 'آخر ليلة ${last.sleepMin ~/ 60} س ${(last.sleepMin % 60).toString().padLeft(2, '0')} د · كفاءة ${last.efficiency ?? 0}%',
                                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          Icon(LucideIcons.chevronLeft, size: 18, color: scheme.onSurfaceVariant),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: Insets.s),
              Reveal(
                delay: 35,
                child: Consumer(
                  builder: (context, ref, _) {
                    final days = ref.watch(activityDaysProvider).asData?.value ?? const <ActivityDay>[];
                    final todayKey = ActivityDao.keyFor(DateTime.now());
                    final today = days.where((d) => d.dateKey == todayKey).firstOrNull;
                    return AppCard(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const WalkScreen()),
                      ),
                      padding: const EdgeInsets.all(Insets.l),
                      child: Row(
                        children: [
                          IconBadge(icon: LucideIcons.personStanding, color: scheme.primary),
                          const SizedBox(width: Insets.m),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('المشي والجري', style: text.titleSmall),
                                Text(
                                  today == null || today.steps == 0
                                      ? 'لسه مفيش خطوات النهارده'
                                      : '${today.steps} خطوة النهارده · ${(today.distanceM / 1000).toStringAsFixed(1)} كم تقديري',
                                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          Icon(LucideIcons.chevronLeft, size: 18, color: scheme.onSurfaceVariant),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: Insets.l),
              Reveal(
                delay: 40,
                child: AppCard(
                  padding: const EdgeInsets.all(Insets.l),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeader(title: 'حجم التدريب في آخر 7 أيام'),
                      const SizedBox(height: Insets.m),
                      SizedBox(
                        height: 168,
                        child: weekly.when(
                          data: (days) => _WeeklyBars(days: days),
                          loading: () => const Center(child: CircularProgressIndicator()),
                          error: (e, _) => const Center(child: Text('—')),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Insets.xl),
              SectionHeader(title: 'آخر الجلسات'),
              recent.when(
                data: (list) => Column(
                  children: [
                    for (final s in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: Insets.s),
                        child: AppCard(
                          padding: const EdgeInsets.all(Insets.l),
                          child: Row(
                            children: [
                              IconBadge(icon: LucideIcons.dumbbell, color: scheme.primary),
                              const SizedBox(width: Insets.m),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(s.name, style: text.titleSmall),
                                    Text(
                                        '${s.startedAt.day}/${s.startedAt.month} · ${s.totalSets} مجموعة'
                                        '${s.status == 'completed' ? '' : ' · مفتوحة'}',
                                        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                                  ],
                                ),
                              ),
                              Text('${s.volume.toStringAsFixed(0)} كجم', style: text.labelMedium),
                            ],
                          ),
                        ),
                      ),
                    if (list.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text('لا توجد جلسات مسجلة بعد', style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                      ),
                  ],
                ),
                loading: () => const SkeletonList(rows: 3),
                error: (e, _) => const Text('—'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DayVolume {
  const DayVolume(this.date, this.volume);
  final DateTime date;
  final double volume;
  int get weekday => date.weekday;
}

/// Volume for each of the last seven days, oldest first.
final weeklyVolumeProvider = FutureProvider<List<DayVolume>>((ref) async {
  final dao = ref.watch(sessionDaoProvider);
  final totals = await dao.volumeByDay(7);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  // A rolling window that ends today: the last seven days, never a day that
  // has not happened yet.
  return [
    for (var i = 6; i >= 0; i--)
      () {
        final d = today.subtract(Duration(days: i));
        return DayVolume(d, totals[d] ?? 0);
      }(),
  ];
});

class _WeeklyBars extends StatelessWidget {
  const _WeeklyBars({required this.days});
  final List<DayVolume> days;

  static const _monthNames = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];

  static String _short(double v) =>
      v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}k' : v.toStringAsFixed(0);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final maxV = days.fold<double>(0, (a, d) => d.volume > a ? d.volume : a);
    final empty = maxV <= 0;
    final now = DateTime.now();
    final axis = text.labelSmall?.copyWith(fontSize: 9, letterSpacing: 0, color: scheme.onSurfaceVariant);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Spacer(),
            Text('كجم', style: axis),
          ],
        ),
        const SizedBox(height: 2),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // A scale, so a bar height means something.
              SizedBox(
                width: 30,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(empty ? '' : _short(maxV), style: axis),
                    Text(empty ? '' : _short(maxV / 2), style: axis),
                    Text('0', style: axis),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: scheme.outlineVariant),
                      left: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
                    ),
                  ),
                  child: empty
                      ? Center(
                          child: Text(
                            'لا توجد بيانات بعد',
                            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final d in days)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text(
                                        d.volume > 0 ? _short(d.volume) : '',
                                        style: axis,
                                        maxLines: 1,
                                      ),
                                      const SizedBox(height: 3),
                                      FractionallySizedBox(
                                        heightFactor: (d.volume / maxV).clamp(0.0, 1.0) * 0.86 + 0.02,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: Brand.amber,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            const SizedBox(width: 36),
            for (final d in days)
              Expanded(
                child: Column(
                  children: [
                    Text(
                      numText(d.date.day),
                      style: text.labelSmall?.copyWith(
                        letterSpacing: 0,
                        fontWeight: d.date.day == now.day && d.date.month == now.month ? FontWeight.w700 : FontWeight.w600,
                        color: d.date.day == now.day && d.date.month == now.month
                            ? scheme.onSurface
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                    // The month appears where it turns, so the axis is never
                    // ambiguous across a month boundary.
                    Text(
                      d.date.day == 1 || d == days.first
                          ? _monthNames[d.date.month - 1]
                          : '',
                      style: text.labelSmall?.copyWith(fontSize: 8, letterSpacing: 0, color: scheme.onSurfaceVariant),
                      maxLines: 1,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

}
