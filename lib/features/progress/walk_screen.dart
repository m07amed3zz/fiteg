import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/dao/activity_dao.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/motion.dart';
import '../common/ui.dart';

/// Walking and running for today, the week, and the last session.
///
/// Steps, distance and active minutes come from the phone. Distance is an
/// estimate derived from steps, so it is labelled as one; nothing here is
/// measured when nothing measured it.
class WalkScreen extends ConsumerStatefulWidget {
  const WalkScreen({super.key});

  static const List<String> _months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];
  static const int dailyGoal = 10000;
  static const int weeklyGoal = 70000;

  @override
  ConsumerState<WalkScreen> createState() => _WalkScreenState();
}

class _WalkScreenState extends ConsumerState<WalkScreen> {
  bool _busy = false;

  /// Reads the phone. Health Connect first; if it has nothing, the step
  /// counter. Both are optional and either can say no without breaking the page.
  Future<void> _refresh() async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final health = ref.read(healthServiceProvider);
      await health.connect();
      var written = await health.syncRecent();
      final days = await ref.read(activityDaoProvider).recent(1);
      final today = days.where((d) => d.dateKey == ActivityDao.keyFor(DateTime.now())).firstOrNull;
      if (today == null || today.steps == 0) {
        final steps = await health.pedometerToday();
        if (steps != null) {
          await health.savePedometerSteps(steps);
          written++;
        }
      }
      ref.invalidate(activityDaysProvider);
      ref.invalidate(lastWalkProvider);
      messenger.showSnackBar(SnackBar(
        content: Text(written > 0 ? 'اتقرأ $written يوم من الصحة.' : 'مفيش بيانات جديدة. اتأكد إن Health Connect متاح ومصرح للتطبيق.'),
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final days = ref.watch(activityDaysProvider);
    final lastWalk = ref.watch(lastWalkProvider);

    return AppBackground(
      scene: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          actions: [
            IconButton(
              onPressed: _busy ? null : _refresh,
              icon: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(LucideIcons.activity, size: 20),
              tooltip: 'اقرأ من الصحة',
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: days.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => ErrorState(title: 'مش قادر أقرا بيانات المشي', onRetry: () => ref.invalidate(activityDaysProvider)),
            data: (list) {
              final now = DateTime.now();
              final todayKey = ActivityDao.keyFor(now);
              final today = list.where((d) => d.dateKey == todayKey).firstOrNull;
              final steps = today?.steps ?? 0;
              final remaining = (WalkScreen.dailyGoal - steps).clamp(0, WalkScreen.dailyGoal);
              final weekTotal = list.fold<int>(0, (a, d) => a + d.steps);
              final weekLeft = (WalkScreen.weeklyGoal - weekTotal).clamp(0, WalkScreen.weeklyGoal);
              final active = list.where((d) => d.steps > 0).length;
              final best = list.isEmpty ? 0 : list.map((d) => d.steps).reduce((a, b) => a > b ? a : b);
              final avg = active == 0 ? 0 : (weekTotal / active).round();
              final km = ((today?.distanceM ?? 0) / 1000);

              return ListView(
                padding: const EdgeInsets.fromLTRB(Insets.page, 0, Insets.page, 40),
                children: [
                  Reveal(child: Text('المشي والجري', style: text.displaySmall)),
                  const SizedBox(height: Insets.xs),
                  Reveal(
                    delay: 20,
                    child: Text('النهارده · ${now.day} ${WalkScreen._months[now.month - 1]}',
                        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ),
                  const SizedBox(height: Insets.l),
                  Reveal(delay: 40, child: _TodayCard(steps: steps, remaining: remaining, km: km, activeMin: today?.activeMin ?? 0, kcal: today?.kcal ?? 0)),
                  const SizedBox(height: Insets.l),
                  Reveal(delay: 60, child: _WeekStepsCard(days: list, total: weekTotal)),
                  if (lastWalk.asData?.value != null) ...[
                    const SizedBox(height: Insets.l),
                    Reveal(delay: 70, child: _LastSessionCard(session: lastWalk.asData!.value!)),
                  ],
                  const SizedBox(height: Insets.l),
                  Reveal(
                    delay: 80,
                    child: _WeekGoalCard(total: weekTotal, left: weekLeft, best: best, avg: avg, active: active),
                  ),
                  const SizedBox(height: Insets.l),
                  Reveal(
                    delay: 90,
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _startSession('run'),
                            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 18)),
                            child: const Text('ابدأ جري'),
                          ),
                        ),
                        const SizedBox(width: Insets.m),
                        Expanded(
                          flex: 2,
                          child: FilledButton(
                            onPressed: () => _startSession('walk'),
                            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 18)),
                            child: const Text('ابدأ مشي'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Insets.s),
                  Text(
                    'الجلسة بتشتغل والتطبيق مفتوح. لو قفلت التطبيق الجلسة بتقف.',
                    textAlign: TextAlign.center,
                    style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _startSession(String kind) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(kind == 'run' ? 'تتبع الجري محتاج عداد الخطوات — لسه مش متوصل.' : 'تتبع المشي محتاج عداد الخطوات — لسه مش متوصل.'),
      ),
    );
  }
}

String _thousands(int n) {
  final s = n.abs().toString();
  final out = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return (n < 0 ? '-' : '') + out.toString();
}

String _weekdayLetter(DateTime d) => const ['ن', 'ت', 'ر', 'خ', 'ج', 'س', 'ح'][d.weekday - 1];

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.steps, required this.remaining, required this.km, required this.activeMin, required this.kcal});
  final int steps;
  final int remaining;
  final double km;
  final int activeMin;
  final int kcal;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final progress = (steps / WalkScreen.dailyGoal).clamp(0.0, 1.0);

    return AppCard(
      padding: const EdgeInsets.all(Insets.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('خطوات النهارده', style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                    const SizedBox(height: Insets.xs),
                    Text(
                      remaining == 0 ? 'خلصت هدف اليوم' : 'فاضل ${_thousands(remaining)}',
                      style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: Insets.xs),
                    Text(
                      remaining == 0
                          ? 'هدف الـ${_thousands(WalkScreen.dailyGoal)} خطوة اتحقق.'
                          : 'حوالي ${(remaining * 0.00078).toStringAsFixed(1)} كم كمان وتخلص هدف اليوم',
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Insets.m),
              ProgressRing(
                value: progress,
                size: 108,
                stroke: 12,
                colors: const [Brand.amber, Brand.amberDeep],
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_thousands(steps), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    Text('من ${_thousands(WalkScreen.dailyGoal)}', style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: Insets.xxl),
          Row(
            children: [
              Expanded(child: StatTile(value: km.toStringAsFixed(1), unit: 'كم', label: 'المسافة · تقديري', alignment: CrossAxisAlignment.center)),
              Expanded(child: StatTile(value: '$activeMin', unit: 'د', label: 'وقت نشط', alignment: CrossAxisAlignment.center)),
              Expanded(child: StatTile(value: _thousands(kcal), label: 'سعرة', alignment: CrossAxisAlignment.center)),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeekStepsCard extends StatelessWidget {
  const _WeekStepsCard({required this.days, required this.total});
  final List<ActivityDay> days;
  final int total;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final byKey = {for (final d in days) d.dateKey: d};
    final slots = [
      for (var i = 6; i >= 0; i--)
        () {
          final d = today.subtract(Duration(days: i));
          return (d, byKey[ActivityDao.keyFor(d)]);
        }(),
    ];
    final maxSteps = days.isEmpty ? 1 : days.map((d) => d.steps).reduce((a, b) => a > b ? a : b);

    return AppCard(
      padding: const EdgeInsets.all(Insets.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: SectionHeader(title: 'الخطوات آخر 7 أيام')),
              Text(_thousands(total), style: text.titleSmall?.copyWith(color: Brand.amber, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: Insets.m),
          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (date, day) in slots)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          width: 20,
                          height: day == null ? 10 : (18 + (day.steps / maxSteps) * 96),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            gradient: day != null && date == today ? Brand.amberGradient : null,
                            color: day == null
                                ? scheme.onSurface.withValues(alpha: 0.08)
                                : (date == today ? null : scheme.onSurface.withValues(alpha: 0.22)),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(_weekdayLetter(date), style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LastSessionCard extends StatelessWidget {
  const _LastSessionCard({required this.session});
  final WalkSession session;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final kind = session.kind == 'run' ? 'جري' : 'مشي سريع';
    final t = session.startedAt;
    final time = '${t.hour % 12 == 0 ? 12 : t.hour % 12}:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'ص' : 'م'}';
    final pace = session.paceMinPerKm;
    final paceText = pace <= 0 ? '—' : '${pace.floor()}:${((pace - pace.floor()) * 60).round().toString().padLeft(2, '0')} د/كم';

    return AppCard(
      padding: const EdgeInsets.all(Insets.m),
      child: Row(
        children: [
          IconBadge(icon: LucideIcons.personStanding, color: scheme.primary),
          const SizedBox(width: Insets.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$kind · ${session.minutes} دقيقة', style: text.titleSmall),
                Text(
                  '${(session.distanceM / 1000).toStringAsFixed(1)} كم · $paceText',
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Text(time, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _WeekGoalCard extends StatelessWidget {
  const _WeekGoalCard({required this.total, required this.left, required this.best, required this.avg, required this.active});
  final int total;
  final int left;
  final int best;
  final int avg;
  final int active;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final progress = (total / WalkScreen.weeklyGoal).clamp(0.0, 1.0);

    return AppCard(
      padding: const EdgeInsets.all(Insets.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: SectionHeader(title: 'هدف الأسبوع')),
              Text('${_thousands(WalkScreen.weeklyGoal)} / ${_thousands(total)}',
                  style: text.titleSmall?.copyWith(color: Brand.amber, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: Insets.m),
          ClipRRect(
            borderRadius: BorderRadius.circular(Radii.pill),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: scheme.onSurface.withValues(alpha: 0.08),
              valueColor: const AlwaysStoppedAnimation<Color>(Brand.amber),
            ),
          ),
          const SizedBox(height: Insets.s),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              'فاضل ${_thousands(left)} خطوة على آخر الأسبوع',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          const Divider(height: Insets.xxl),
          Row(
            children: [
              Expanded(child: StatTile(value: _thousands(best), label: 'أفضل يوم', alignment: CrossAxisAlignment.center)),
              Expanded(child: StatTile(value: _thousands(avg), label: 'متوسط يومي', alignment: CrossAxisAlignment.center)),
              Expanded(child: StatTile(value: '$active', label: 'أيام نشطة', alignment: CrossAxisAlignment.center)),
            ],
          ),
        ],
      ),
    );
  }
}
