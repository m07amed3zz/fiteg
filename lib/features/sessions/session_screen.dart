import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/dao/session_dao.dart';
import '../../core/notifications.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../common/app_background.dart';
import '../common/motion.dart';
import '../common/ui.dart';
import 'exercise_picker_screen.dart';
import 'session_summary_screen.dart';

/// The live workout screen: log weight and reps per set, add or drop
/// exercises, rest timer, and finish.
class SessionScreen extends ConsumerStatefulWidget {
  const SessionScreen({super.key, required this.sessionId});
  final String sessionId;

  @override
  ConsumerState<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends ConsumerState<SessionScreen> {
  Timer? _ticker;
  Timer? _rest;
  int _restLeft = 0;
  int _elapsed = 0;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsed++);
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _rest?.cancel();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(sessionProvider(widget.sessionId));
    ref.invalidate(activeSessionProvider);
  }

  void _startRest(int seconds) {
    _rest?.cancel();
    // The in-app chip counts down, and the system notification covers the case
    // where the phone is locked or the app is in the background.
    final prefs = ref.read(notifPrefsProvider).asData?.value ?? const NotifPrefs();
    if (prefs.rest) {
      NotificationService.instance.scheduleRestOver(
        seconds,
        title: 'خلصت الراحة',
        body: 'يلا المجموعة الجاية.',
        quietFrom: prefs.quiet ? prefs.quietFrom : null,
        quietTo: prefs.quiet ? prefs.quietTo : null,
      );
    }
    setState(() => _restLeft = seconds);
    _rest = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _restLeft--);
      if (_restLeft <= 0) t.cancel();
    });
  }

  Future<void> _editSet(SessionView s, SessionExercise ex, LoggedSet? set) async {
    final weight = TextEditingController(text: set?.weightKg?.toStringAsFixed(1) ?? _suggestedWeight(s, ex).toStringAsFixed(1));
    final reps = TextEditingController(text: (set?.reps ?? 8).toString());
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(set == null ? 'مجموعة جديدة' : 'تعديل المجموعة'),
        content: Row(
          children: [
            Expanded(
              child: TextField(
                controller: weight,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'الوزن (كجم)'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: reps,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'التكرارات'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          PressScale(child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ'))),
        ],
      ),
    );
    // The dialog is gone: take what it held, then release the controllers.
    final weightText = weight.text;
    final repsText = reps.text;
    weight.dispose();
    reps.dispose();
    if (result != true) return;
    final w = double.tryParse(weightText.replaceAll(',', '.'));
    final r = int.tryParse(repsText);
    final dao = ref.read(sessionDaoProvider);
    if (set == null) {
      await dao.logSet(sessionExerciseId: ex.id, sessionId: s.id, weightKg: w, reps: r);
    } else {
      await dao.updateSet(set.id, s.id, weightKg: w, reps: r, clearWeight: w == null, clearReps: r == null);
    }
    _refresh();
    _startRest(90);
  }

  double _suggestedWeight(SessionView s, SessionExercise ex) {
    final done = ex.sets.where((x) => x.weightKg != null);
    if (done.isNotEmpty) return done.last.weightKg!;
    return 20;
  }

  Future<void> _pickExercise(SessionView s) async {
    final picked = await Navigator.of(context).push<String>(sharedAxisRoute(const ExercisePickerScreen()));
    if (picked == null) return;
    await ref.read(sessionDaoProvider).addExercise(s.id, picked);
    _refresh();
  }

  Future<void> _finish(SessionView s) async {
    final dao = ref.read(sessionDaoProvider);
    final summary = await dao.finish(s.id);
    _refresh();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(sharedAxisRoute(SessionSummaryScreen(summary: summary)));
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final settings = ref.watch(settingsProvider);
    final isArabic = settings.locale == 'ar';
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final session = ref.watch(sessionProvider(widget.sessionId));

    return AppBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(session.value?.name ?? 'جلسة'),
        actions: [
          TextButton(
            onPressed: session.value == null ? null : () => _finish(session.value!),
            child: const Text('إنهاء'),
          ),
        ],
      ),
      body: session.when(
        data: (s) {
          if (s == null) return const Center(child: Text('—'));
          // Real elapsed time, not a counter that pauses with the screen.
          final minutes = s.duration.inSeconds ~/ 60;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Insets.page, 8, Insets.page, 8),
                child: Row(
                  children: [
                    Icon(LucideIcons.timer, size: 16, color: scheme.primary),
                    const SizedBox(width: 6),
                    Text('$minutes د', style: text.labelMedium),
                    const SizedBox(width: 16),
                    Text('${s.totalSets} مجموعة', style: text.labelMedium),
                    const SizedBox(width: 16),
                    Text('${s.volume.toStringAsFixed(0)} كجم', style: text.labelMedium),
                    const Spacer(),
                    if (_restLeft > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(Radii.pill),
                        ),
                        child: Text('راحة ${_restLeft}s', style: text.labelSmall?.copyWith(color: scheme.primary)),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(Insets.page, 0, Insets.page, 120),
                  children: [
                    if (s.exercises.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: EmptyState(
                          icon: LucideIcons.dumbbell,
                          title: 'ابدأ بتمرين',
                          body: 'اختر تمرينًا من المكتبة أو من البرنامج.',
                        ),
                      ),
                    for (var i = 0; i < s.exercises.length; i++)
                      _ExerciseBlock(
                        session: s,
                        exercise: s.exercises[i],
                        index: i,
                        isArabic: isArabic,
                        onAddSet: () => _editSet(s, s.exercises[i], null),
                        onEditSet: (set) => _editSet(s, s.exercises[i], set),
                        onRemoveSet: (set) async {
                          await ref.read(sessionDaoProvider).deleteSet(set.id, s.id);
                          _refresh();
                        },
                        onRemove: () async {
                          await ref.read(sessionDaoProvider).removeExercise(s.exercises[i].id, s.id);
                          _refresh();
                        },
                        onMove: (delta) async {
                          final ids = s.exercises.map((e) => e.id).toList();
                          final j = i + delta;
                          if (j < 0 || j >= ids.length) return;
                          final moved = ids.removeAt(i);
                          ids.insert(j, moved);
                          await ref.read(sessionDaoProvider).moveExercise(s.id, ids);
                          _refresh();
                        },
                      ),
                  ],
                ),
              ),
            ],
          );
        },
        loading: () => const SkeletonList(rows: 4),
        error: (e, _) => Center(child: Text(l.errorTitle)),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Insets.page, 8, Insets.page, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: session.value == null ? null : () => _pickExercise(session.value!),
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: const Text('أضف تمرين'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PressScale(child: FilledButton(
                  onPressed: session.value == null ? null : () => _finish(session.value!),
                  child: const Text('إنهاء الجلسة'),
                )),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _ExerciseBlock extends StatelessWidget {
  const _ExerciseBlock({
    required this.session,
    required this.exercise,
    required this.index,
    required this.isArabic,
    required this.onAddSet,
    required this.onEditSet,
    required this.onRemoveSet,
    required this.onRemove,
    required this.onMove,
  });

  final SessionView session;
  final SessionExercise exercise;
  final int index;
  final bool isArabic;
  final VoidCallback onAddSet;
  final void Function(LoggedSet) onEditSet;
  final void Function(LoggedSet) onRemoveSet;
  final VoidCallback onRemove;
  final void Function(int delta) onMove;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.m),
      child: AppCard(
        padding: const EdgeInsets.all(Insets.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBadge(icon: LucideIcons.dumbbell, color: scheme.primary, size: 34),
                const SizedBox(width: Insets.s),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(exercise.nameAr, style: text.titleMedium),
                      Text(exercise.nameEn, style: text.bodySmall),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'لتحت',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(width: 30, height: 30),
                  padding: EdgeInsets.zero,
                  onPressed: () => onMove(1),
                  icon: Icon(LucideIcons.chevronDown, size: 16, color: scheme.onSurfaceVariant),
                ),
                IconButton(
                  tooltip: 'لفوق',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(width: 30, height: 30),
                  padding: EdgeInsets.zero,
                  onPressed: () => onMove(-1),
                  icon: Icon(LucideIcons.chevronUp, size: 16, color: scheme.onSurfaceVariant),
                ),
                IconButton(
                  tooltip: 'حذف',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(width: 30, height: 30),
                  padding: EdgeInsets.zero,
                  onPressed: onRemove,
                  icon: Icon(LucideIcons.trash2, size: 16, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: Insets.s),
            for (final set in exercise.sets)
              InkWell(
                onTap: () => onEditSet(set),
                onLongPress: () => onRemoveSet(set),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${set.setIndex + 1}', style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
                      const SizedBox(width: 10),
                      Text('${set.weightKg?.toStringAsFixed(1) ?? '-'} كجم', style: text.bodyMedium),
                      const SizedBox(width: 8),
                      Text('× ${set.reps ?? '-'}', style: text.bodyMedium),
                      const SizedBox(width: 10),
                      Text('${set.volume.toStringAsFixed(0)} كجم', style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: onAddSet,
                icon: const Icon(LucideIcons.plus, size: 16),
                label: const Text('سجّل مجموعة'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
