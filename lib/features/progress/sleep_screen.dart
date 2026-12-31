import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/dao/sleep_dao.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/motion.dart';
import '../common/ui.dart';

/// Sleep, read from whatever measured the night.
///
/// The stage card is always on screen: a night nobody measured still shows the
/// card with the line that says where stages come from, instead of a chart of
/// invented numbers.
class SleepScreen extends ConsumerStatefulWidget {
  const SleepScreen({super.key});

  static const List<String> _months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];

  @override
  ConsumerState<SleepScreen> createState() => _SleepScreenState();
}

class _SleepScreenState extends ConsumerState<SleepScreen> {
  bool _busy = false;

  /// Health Connect is optional. Asking, then reading, is one tap; a phone
  /// without it keeps whatever was typed in by hand.
  Future<void> _refresh() async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final health = ref.read(healthServiceProvider);
      final granted = await health.connect();
      final written = await health.syncRecent();
      ref.invalidate(sleepNightsProvider);
      messenger.showSnackBar(SnackBar(
        content: Text(!granted
            ? 'مفيش تصريح من Health Connect. تقدر تسجّل الليلة بإيدك.'
            : (written > 0 ? 'اتقرأ $written سجل من الصحة.' : 'مفيش ليالي جديدة في Health Connect.')),
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addManually() async {
    final night = await showModalBottomSheet<SleepNight>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ManualNightSheet(),
    );
    if (night == null) return;
    await ref.read(sleepDaoProvider).save(night);
    ref.invalidate(sleepNightsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final nights = ref.watch(sleepNightsProvider);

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
            IconButton(
              onPressed: _addManually,
              icon: const Icon(LucideIcons.plus, size: 20),
              tooltip: 'سجّل ليلة',
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: nights.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => ErrorState(title: 'مش قادر أقرا بيانات النوم', onRetry: () => ref.invalidate(sleepNightsProvider)),
            data: (list) {
              final last = list.isEmpty ? null : list.last;
              final now = DateTime.now();
              return ListView(
                padding: const EdgeInsets.fromLTRB(Insets.page, 0, Insets.page, 40),
                children: [
                  Reveal(child: Text('النوم', style: text.displaySmall)),
                  const SizedBox(height: Insets.xs),
                  Reveal(
                    delay: 20,
                    child: Text(
                      'آخر ${list.length} ليالي · ${SleepScreen._months[now.month - 1]} ${now.year}',
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  const SizedBox(height: Insets.l),
                  Reveal(delay: 40, child: _HeroCard(night: last, months: SleepScreen._months)),
                  const SizedBox(height: Insets.l),
                  Reveal(delay: 60, child: _StagesCard(night: last)),
                  const SizedBox(height: Insets.l),
                  Reveal(delay: 80, child: _WeekCard(nights: list, months: SleepScreen._months)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

String _hm(int minutes) => '${minutes ~/ 60} س ${(minutes % 60).toString().padLeft(2, '0')} د';

String _clock(DateTime? t) => t == null ? '—' : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String _dayMonth(DateTime d, List<String> months) => '${d.day} ${months[d.month - 1]}';

String _weekdayLetter(DateTime d) => const ['ن', 'ت', 'ر', 'خ', 'ج', 'س', 'ح'][d.weekday - 1];

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.night, required this.months});
  final SleepNight? night;
  final List<String> months;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final eff = night?.efficiency ?? 0;
    final label = eff >= 85 ? 'ممتاز' : eff >= 70 ? 'كويس' : night == null ? '—' : 'محتاج نوم أكتر';
    final badgeColor = eff >= 85 ? Brand.sage : eff >= 70 ? Brand.amber : Brand.amberDeep;

    return AppCard(
      padding: const EdgeInsets.all(Insets.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(Radii.pill),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
                ),
                child: Text(label, style: text.labelMedium?.copyWith(color: badgeColor)),
              ),
              const Spacer(),
              Text(
                night == null ? 'مفيش ليلة مسجلة' : 'آخر ليلة · ${_dayMonth(night!.date, months)}',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: Insets.l),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ProgressRing(
                value: (eff / 100).clamp(0, 1).toDouble(),
                size: 104,
                stroke: 12,
                colors: const [Brand.amber, Brand.amberDeep],
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$eff%', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    Text('كفاءة', style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
              const SizedBox(width: Insets.l),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      night == null ? '—' : _hm(night!.sleepMin),
                      style: text.displaySmall?.copyWith(fontWeight: FontWeight.w800, height: 1.1),
                    ),
                    Text('إجمالي النوم', style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                    const SizedBox(height: Insets.m),
                    Row(
                      children: [
                        _TimeLabel(label: 'نم', value: _clock(night?.bedtime), color: scheme.onSurface),
                        const SizedBox(width: Insets.l),
                        _TimeLabel(label: 'صحو', value: _clock(night?.wakeTime), color: scheme.onSurface),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimeLabel extends StatelessWidget {
  const _TimeLabel({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: text.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w700)),
        Text(label, style: text.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

class _StagesCard extends StatelessWidget {
  const _StagesCard({required this.night});
  final SleepNight? night;

  static const Color deep = Color(0xFFD1532B);
  static const Color light = Color(0xFFF0B13F);
  static const Color rem = Color(0xFF4A9D7C);
  static const Color awake = Color(0xFF8A8F98);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final n = night;
    final inBed = n == null ? 0 : (n.inBedMin > 0 ? n.inBedMin : n.sleepMin + n.awakeMin);
    final rows = <(String, int, Color)>[
      ('صحو', n?.awakeMin ?? 0, awake),
      ('REM', n?.remMin ?? 0, rem),
      ('خفيف', n?.lightMin ?? 0, light),
      ('عميق', n?.deepMin ?? 0, deep),
    ];

    return AppCard(
      padding: const EdgeInsets.all(Insets.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: SectionHeader(title: 'مراحل النوم')),
              Text(
                inBed > 0 ? 'في السرير ${_hm(inBed)}' : '',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: Insets.m),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 46,
                    child: Text(r.$1, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ),
                  Expanded(child: _StageTrack(minutes: r.$2, total: inBed, color: r.$3)),
                ],
              ),
            ),
          const SizedBox(height: Insets.s),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final t in const ['11م', '1ص', '3ص', '5ص', '7ص'])
                Text(t, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ),
          const Divider(height: Insets.xxl),
          Wrap(
            spacing: Insets.l,
            runSpacing: Insets.s,
            children: [
              _Legend(color: deep, name: 'عميق', minutes: n?.deepMin ?? 0),
              _Legend(color: light, name: 'خفيف', minutes: n?.lightMin ?? 0),
              _Legend(color: rem, name: 'REM', minutes: n?.remMin ?? 0),
              _Legend(color: awake, name: 'صحو', minutes: n?.awakeMin ?? 0),
            ],
          ),
          const SizedBox(height: Insets.m),
          Text(
            'مراحل النوم بتيجي من ساعة أو Health Connect.',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _StageTrack extends StatelessWidget {
  const _StageTrack({required this.minutes, required this.total, required this.color});
  final int minutes;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final share = total > 0 ? (minutes / total).clamp(0.0, 1.0) : 0.0;
    return Container(
      height: 14,
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: FractionallySizedBox(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: share == 0 ? 0.02 : share,
        child: Container(
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(Radii.pill)),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.name, required this.minutes});
  final Color color;
  final String name;
  final int minutes;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SizedBox(
      width: 140,
      child: Row(
        children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(name, style: text.bodySmall),
          const SizedBox(width: 4),
          Text(_hm(minutes), style: text.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.nights, required this.months});
  final List<SleepNight> nights;
  final List<String> months;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    // Seven slots ending tonight, so a missing night leaves a gap in place
    // instead of squeezing the chart.
    final today = DateTime.now();
    final byKey = {for (final n in nights) n.dateKey: n};
    final days = [
      for (var i = 6; i >= 0; i--)
        () {
          final d = DateTime(today.year, today.month, today.day).subtract(Duration(days: i));
          return (d, byKey[SleepDao.keyFor(d)]);
        }(),
    ];
    final logged = days.where((e) => e.$2 != null).toList();
    final avg = logged.isEmpty ? 0 : (logged.fold<int>(0, (a, e) => a + e.$2!.sleepMin) / logged.length).round();
    final maxMin = logged.isEmpty ? 1 : logged.map((e) => e.$2!.sleepMin).reduce((a, b) => a > b ? a : b);

    // Bedtime and consistency are read on a clock, not a calendar: 23:40 and
    // 00:20 are twenty minutes apart, not twenty-three hours.
    int clockMinutes(DateTime t) => (t.hour * 60 + t.minute - 18 * 60 + 24 * 60) % (24 * 60);
    final bedtimes = logged.where((e) => e.$2!.bedtime != null).map((e) => clockMinutes(e.$2!.bedtime!)).toList();
    final avgBed = bedtimes.isEmpty ? null : ((bedtimes.reduce((a, b) => a + b) / bedtimes.length).round() + 18 * 60) % (24 * 60);
    final spread = logged.isEmpty
        ? 0.0
        : logged.map((e) => (e.$2!.sleepMin - avg).abs()).reduce((a, b) => a + b) / logged.length;
    final consistency = avg == 0 ? 0 : (100 - (spread / avg * 100)).clamp(0, 100).round();

    return AppCard(
      padding: const EdgeInsets.all(Insets.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: SectionHeader(title: 'متوسط النوم آخر 7 أيام')),
              if (avg > 0)
                Text(_hm(avg), style: text.titleSmall?.copyWith(color: Brand.amber, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: Insets.m),
          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (date, night) in days)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          width: 20,
                          height: night == null ? 10 : (18 + (night.sleepMin / maxMin) * 96),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            gradient: night != null && date.day == today.day ? Brand.amberGradient : null,
                            color: night == null
                                ? scheme.onSurface.withValues(alpha: 0.08)
                                : (date.day == today.day ? null : scheme.onSurface.withValues(alpha: 0.22)),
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
          const Divider(height: Insets.xxl),
          Row(
            children: [
              Expanded(child: StatTile(value: '${logged.length}', label: 'ليلة مسجلة', alignment: CrossAxisAlignment.center)),
              Expanded(
                child: StatTile(
                  value: avgBed == null
                      ? '—'
                      : '${(avgBed ~/ 60).toString().padLeft(2, '0')}:${(avgBed % 60).toString().padLeft(2, '0')}',
                  label: 'متوسط النوم',
                  alignment: CrossAxisAlignment.center,
                ),
              ),
              Expanded(child: StatTile(value: '$consistency%', label: 'الانتظام', alignment: CrossAxisAlignment.center)),
            ],
          ),
        ],
      ),
    );
  }
}


/// A night typed in by hand: when he went to bed and when he woke. Stages stay
/// empty because nothing measured them, and the stage card says so.
class _ManualNightSheet extends StatefulWidget {
  const _ManualNightSheet();

  @override
  State<_ManualNightSheet> createState() => _ManualNightSheetState();
}

class _ManualNightSheetState extends State<_ManualNightSheet> {
  TimeOfDay _bed = const TimeOfDay(hour: 23, minute: 30);
  TimeOfDay _wake = const TimeOfDay(hour: 7, minute: 30);

  Future<void> _pick({required bool bed}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: bed ? _bed : _wake,
      helpText: bed ? 'وقت النوم' : 'وقت الصحوة',
    );
    if (picked == null) return;
    setState(() => bed ? _bed = picked : _wake = picked);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Bedtime is on the evening before the morning it is filed under.
    DateTime bedtime() => DateTime(today.year, today.month, today.day - 1, _bed.hour, _bed.minute);
    DateTime wake() => DateTime(today.year, today.month, today.day, _wake.hour, _wake.minute);

    final minutes = wake().difference(bedtime()).inMinutes;
    final valid = minutes > 0 && minutes <= 16 * 60;

    return Padding(
      padding: EdgeInsets.fromLTRB(Insets.page, Insets.l, Insets.page, Insets.page + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('سجّل ليلة', style: text.titleMedium),
          const SizedBox(height: Insets.s),
          Text(
            'المراحل مش هتتحسب من الإدخال اليدوي — بتيجي من ساعة أو Health Connect.',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: Insets.m),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _pick(bed: true),
                  child: Text('نم ${_bed.format(context)}'),
                ),
              ),
              const SizedBox(width: Insets.m),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _pick(bed: false),
                  child: Text('صحو ${_wake.format(context)}'),
                ),
              ),
            ],
          ),
          const SizedBox(height: Insets.m),
          Text(
            valid ? 'إجمالي ${minutes ~/ 60} س ${(minutes % 60).toString().padLeft(2, '0')} د' : 'الوقت مش منطقي — راجع الساعتين.',
            style: text.bodySmall?.copyWith(color: valid ? scheme.onSurfaceVariant : scheme.error),
          ),
          const SizedBox(height: Insets.l),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: valid
                  ? () => Navigator.of(context).pop(SleepNight(
                        dateKey: SleepDao.keyFor(today),
                        bedtime: bedtime(),
                        wakeTime: wake(),
                        source: 'manual',
                      ))
                  : null,
              child: const Text('احفظ'),
            ),
          ),
        ],
      ),
    );
  }
}
