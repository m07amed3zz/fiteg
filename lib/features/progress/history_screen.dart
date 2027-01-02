import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/dao/history_dao.dart';
import '../../core/format/ar_num.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/ui.dart';

/// The log: every day that had something on it, and every change to the facts
/// that do not reset at midnight.
///
/// The day counters start again each morning; this page is where yesterday
/// still exists - water, meals, calories, the workout, and the weight he
/// logged - and where a change to his height or his goal keeps its date.
final historyDaysProvider = FutureProvider<List<HistoryDay>>((ref) => HistoryDao(ref.watch(appDatabaseProvider)).days());

final historyChangesProvider = FutureProvider<List<HistoryChange>>((ref) => HistoryDao(ref.watch(appDatabaseProvider)).changes());

const Map<String, String> _fieldLabels = <String, String>{
  'height_cm': 'الطول',
  'weight_kg': 'الوزن',
  'birth_date': 'تاريخ الميلاد',
  'target_weight_kg': 'الوزن المستهدف',
  'activity_level': 'مستوى النشاط',
  'goal': 'الهدف',
};

String _goal(String value) => switch (value) {
      'bulk' => 'تضخيم',
      'cut' => 'تنشيف',
      'maintain' => 'ثبات',
      _ => value,
    };

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AsyncValue<List<HistoryDay>> daysAsync = ref.watch(historyDaysProvider);
    final AsyncValue<List<HistoryChange>> changesAsync = ref.watch(historyChangesProvider);
    final List<HistoryChange> changes = changesAsync.asData?.value ?? const <HistoryChange>[];
    final List<HistoryDay> days = (daysAsync.asData?.value ?? const <HistoryDay>[])
        .where((HistoryDay d) => d.hasAnything || _isToday(d.date))
        .toList();

    String date(DateTime d) => '${d.day}/${d.month}/${d.year}';
    String weekday(DateTime d) => switch (d.weekday) {
          1 => 'الاثنين',
          2 => 'الثلاثاء',
          3 => 'الأربعاء',
          4 => 'الخميس',
          5 => 'الجمعة',
          6 => 'السبت',
          _ => 'الأحد',
        };

    return AppBackground(
      scene: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('السجل')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(Insets.page, Insets.s, Insets.page, 32),
          children: <Widget>[
            if (changes.isNotEmpty) ...<Widget>[
              const SectionHeader(title: 'تغييرات في بياناتك'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: Insets.s),
                child: Column(
                  children: <Widget>[
                    for (int i = 0; i < changes.length && i < 12; i++)
                      ListTile(
                        dense: true,
                        leading: Icon(Icons.tune_rounded, size: 18, color: scheme.primary),
                        title: Text(
                          '${_fieldLabels[changes[i].field] ?? changes[i].field}: '
                          '${_value(changes[i].field, changes[i].oldValue)} ← ${_value(changes[i].field, changes[i].newValue)}',
                          style: theme.textTheme.bodyMedium,
                        ),
                        trailing: Text(date(changes[i].at), style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Insets.l),
            ],
            const SectionHeader(title: 'الأيام'),
            if (days.isEmpty)
              const AppCard(child: Text('لسه مفيش أيام متسجلة. أول ما تسجّل ميه أو وجبة هتظهر هنا.'))
            else
              for (final HistoryDay day in days)
                Padding(
                  padding: const EdgeInsets.only(bottom: Insets.s),
                  child: AppCard(
                    padding: const EdgeInsets.all(Insets.m),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Text('${weekday(day.date)} ${date(day.date)}', style: theme.textTheme.titleSmall),
                            const Spacer(),
                            if (_isToday(day.date))
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(Radii.pill),
                                ),
                                child: Text('النهارده', style: theme.textTheme.labelSmall?.copyWith(color: scheme.primary)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: <Widget>[
                            _Chip(icon: Icons.local_fire_department_rounded, text: '${numText(day.kcal)} سعرة'),
                            _Chip(icon: Icons.restaurant_rounded, text: '${numText(day.meals)} وجبة'),
                            _Chip(icon: Icons.water_drop_rounded, text: '${numText(day.waterMl)} مل'),
                            if (day.workouts > 0)
                              _Chip(icon: Icons.fitness_center_rounded, text: '${numText(day.sets)} مجموعة'),
                            if (day.volumeKg > 0) _Chip(icon: Icons.scale_rounded, text: '${numText(day.volumeKg)} كجم حمل'),
                            if (day.weightKg != null) _Chip(icon: Icons.monitor_weight_rounded, text: '${numText(day.weightKg!, decimals: 1)} كجم'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  static bool _isToday(DateTime d) {
    final DateTime now = DateTime.now();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  static String _value(String field, String? raw) {
    if (raw == null || raw.isEmpty) return '—';
    if (field == 'goal') return _goal(raw);
    final num? n = num.tryParse(raw);
    if (n == null) return raw;
    if (field == 'weight_kg' || field == 'target_weight_kg') return '${numText(n, decimals: 1)} كجم';
    if (field == 'height_cm') return '${numText(n)} سم';
    return numText(n);
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: scheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(text, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: 0)),
        ],
      ),
    );
  }
}
