import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:exercise_player_3d/exercise_player_3d.dart' hide Exercise;
import 'package:material_ui/material_ui.dart';

import '../../core/db/dao/session_dao.dart';
import '../../core/format/ar_num.dart';
import '../../core/models/models.dart';
import '../../core/plan/injury_safety.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../common/app_background.dart';
import '../common/motion.dart';
import '../common/ui.dart';
import '../sessions/session_screen.dart';
import 'e3d_map.dart';
import 'e3d_source.dart';
import 'e3d_skeleton.dart';
import 'e3d_theme.dart';
import 'anatomy_map.dart';
import 'muscle_map.dart';

/// One exercise, laid out the way the mockup showed it: the clip on top, the
/// title and its chips, three rep phases in a single row, the muscle map in two
/// colours, the steps, the mistakes, and the action at the end of the content.
class ExerciseDetailScreen extends ConsumerWidget {
  const ExerciseDetailScreen({super.key, required this.exerciseId});
  final String exerciseId;

  static const Color primaryTone = Color(0xFFFF7A1A);
  static const Color secondaryTone = Color(0xFF26C6DA);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final isArabic = ref.watch(settingsProvider).locale == 'ar';
    final exercise = ref.watch(exerciseByIdProvider(exerciseId));
    final muscles = ref.watch(musclesProvider).asData?.value ?? const <Muscle>[];
    final equipment = ref.watch(equipmentProvider).asData?.value ?? const <Equipment>[];
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('FitEG'),
          centerTitle: true,
          actions: [
            if (exercise.asData?.value != null)
              IconButton(
                tooltip: exercise.value!.isFavorite ? l.removeFavorite : l.addFavorite,
                icon: Icon(
                  exercise.value!.isFavorite ? LucideIcons.bookmarkCheck : LucideIcons.bookmark,
                  color: exercise.value!.isFavorite ? scheme.primary : scheme.onSurfaceVariant,
                ),
                onPressed: () async {
                  await ref.read(exerciseDaoProvider).setFavorite(exerciseId, !exercise.value!.isFavorite);
                  ref.invalidate(exerciseByIdProvider(exerciseId));
                  ref.invalidate(exerciseListProvider);
                },
              ),
          ],
        ),
        body: exercise.when(
          data: (e) {
            if (e == null) return Center(child: Text(l.errorTitle));
            final steps = _steps(e, isArabic);
            final breathing = e.breathing(isArabic).trim();
            final mistakes = _mistakes(e, isArabic);
            return ListView(
              padding: const EdgeInsets.fromLTRB(Insets.page, Insets.xs, Insets.page, 32),
              children: [
                _Hero(exercise: e),
                const SizedBox(height: Insets.l),
                Text(
                  e.name(isArabic),
                  textAlign: TextAlign.start,
                  style: text.displaySmall?.copyWith(fontSize: 30),
                ),
                const SizedBox(height: 2),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    e.name(!isArabic),
                    textAlign: TextAlign.start,
                    style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: 0),
                  ),
                ),
                const SizedBox(height: Insets.s),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Pill(label: _muscle(e.primaryMuscle, muscles, isArabic), tone: primaryTone, filled: true),
                    if (e.equipmentCode != null) _Pill(label: _equipment(e.equipmentCode!, equipment, isArabic)),
                    _Pill(label: _difficulty(e.difficulty, l)),
                    if (e.mechanic != null) _Pill(label: e.mechanic == 'compound' ? (isArabic ? 'مركب' : 'Compound') : (isArabic ? 'عزل' : 'Isolation')),
                  ],
                ),
                const SizedBox(height: Insets.l),
                _WeightHistory(exerciseId: exerciseId, isArabic: isArabic),
                if ((isArabic
                        ? injuryWarningAr(e.slug, ref.watch(onboardingProvider).asData?.value.injuries ?? const <String>{})
                        : injuryWarningEn(e.slug, ref.watch(onboardingProvider).asData?.value.injuries ?? const <String>{}))
                    case final warning?) ...[
                  const SizedBox(height: Insets.m),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(LucideIcons.shieldAlert, size: 16, color: const Color(0xFFFFB020)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          warning,
                          style: text.bodySmall?.copyWith(color: const Color(0xFFFFB020), fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: Insets.xl),
                SectionHeader(title: isArabic ? 'مراحل الحركة' : 'Movement phases'),
                const SizedBox(height: 2),
                Text(
                  isArabic ? '٣ مراحل في شاشة واحدة' : 'Three phases, one view',
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: Insets.s),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, phase) in _phaseNames(isArabic).indexed) ...[
                        if (i > 0) const SizedBox(width: Insets.s),
                        Expanded(
                          child: _PhaseCard(
                            index: i + 1,
                            label: phase,
                            body: i < steps.length ? steps[i] : '',
                            // The picture comes from the same 3D clip the hero
                            // plays, at the clip's own phase frames, so the
                            // cards never show a different model than the
                            // player above them.
                            art: _phaseArt(e, i + 1),
                            arabic: isArabic,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: Insets.xl),
                SectionHeader(title: isArabic ? 'العضلات المستهدفة' : 'Muscles worked'),
                const SizedBox(height: Insets.s),
                AppCard(
                  padding: const EdgeInsets.all(Insets.m),
                  child: Column(
                    children: [
                      if (isMuscleTarget(e.primaryMuscle))
                        AnatomyMap(
                          primary: e.primaryMuscle,
                          secondary: e.secondaryMuscles,
                          primaryColor: primaryTone,
                          secondaryColor: secondaryTone,
                          height: 250,
                        )
                      else
                        _NoMuscleBlock(kind: e.primaryMuscle, isArabic: isArabic),
                      const SizedBox(height: Insets.s),
                      if (isMuscleTarget(e.primaryMuscle)) ...[
                        _MuscleRow(
                          tone: primaryTone,
                          label: isArabic ? 'أساسية' : 'Primary',
                          name: _muscle(e.primaryMuscle, muscles, isArabic),
                        ),
                        for (final m in e.secondaryMuscles.take(3))
                          _MuscleRow(
                            tone: secondaryTone,
                            label: isArabic ? 'ثانوية' : 'Secondary',
                            name: _muscle(m, muscles, isArabic),
                          ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: Insets.xl),
                SectionHeader(title: isArabic ? 'طريقة الأداء الصحيح' : 'How to perform it right'),
                const SizedBox(height: Insets.s),
                AppCard(
                  padding: const EdgeInsets.all(Insets.l),
                  child: Column(
                    children: [
                      for (final (i, step) in steps.indexed)
                        Padding(
                          padding: EdgeInsets.only(bottom: i == steps.length - 1 ? 0 : Insets.m),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: scheme.primary.withValues(alpha: 0.14),
                                ),
                                child: Text(
                                  numText(i + 1),
                                  style: text.labelSmall?.copyWith(color: scheme.primary, letterSpacing: 0),
                                ),
                              ),
                              const SizedBox(width: Insets.m),
                              Expanded(child: Text(step, style: text.bodyMedium?.copyWith(color: scheme.onSurface))),
                            ],
                          ),
                        ),
                      if (breathing.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: Insets.m),
                          child: Divider(height: 1, color: scheme.outlineVariant),
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(LucideIcons.activity, size: 16, color: scheme.primary),
                            const SizedBox(width: 6),
                            Text(isArabic ? 'التنفس' : 'Breathing',
                                style: text.titleSmall?.copyWith(color: scheme.onSurface)),
                            const SizedBox(width: Insets.m),
                            Expanded(
                              child: Text(breathing,
                                  style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (mistakes.isNotEmpty) ...[
                  const SizedBox(height: Insets.l),
                  Container(
                    padding: const EdgeInsets.all(Insets.l),
                    decoration: BoxDecoration(
                      color: scheme.error.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(Radii.card),
                      border: Border.all(color: scheme.error.withValues(alpha: 0.35)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(LucideIcons.triangleAlert, size: 16, color: scheme.error),
                            const SizedBox(width: 6),
                            Text(isArabic ? 'أخطاء شائعة' : 'Common mistakes',
                                style: text.titleSmall?.copyWith(color: scheme.error)),
                          ],
                        ),
                        const SizedBox(height: Insets.s),
                        for (final m in mistakes)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('•  ', style: text.bodySmall?.copyWith(color: scheme.error)),
                                Expanded(child: Text(m, style: text.bodySmall?.copyWith(color: scheme.onSurface))),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: Insets.xl),
                // The action sits at the end of the content, not pinned.
                FilledButton.icon(
                  onPressed: () async {
                    final dao = ref.read(sessionDaoProvider);
                    final id = await dao.startSession(name: isArabic ? 'جلسة حرة' : 'Free session', exerciseIds: [exerciseId]);
                    if (!context.mounted) return;
                    await Navigator.of(context).push(sharedAxisRoute(SessionScreen(sessionId: id)));
                    ref.invalidate(activeSessionProvider);
                  },
                  icon: const Icon(LucideIcons.plus, size: 20),
                  label: Text(isArabic ? 'أضف إلى تمرين' : 'Add to workout'),
                ),
              ],
            );
          },
          loading: () => const SkeletonList(rows: 4),
          error: (e, _) => ErrorState(title: l.errorTitle),
        ),
      ),
    );
  }

  List<String> _steps(Exercise e, bool arabic) {
    final raw = arabic ? e.instructionsAr : e.instructionsEn;
    final parts = raw.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (parts.length > 1) return parts;
    return raw.split(RegExp(r'(?<=[.۔])\s+')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }

  List<String> _mistakes(Exercise e, bool arabic) {
    final raw = arabic ? e.mistakesAr : e.mistakesEn;
    return raw.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).take(4).toList();
  }

  List<String> _phaseNames(bool arabic) => arabic
      ? const ['وضع البداية', 'الدفع', 'الإقفال']
      : const ['Start', 'Drive', 'Lockout'];

  String _muscle(String code, List<Muscle> muscles, bool arabic) {
    for (final m in muscles) {
      if (m.code == code) return m.label(arabic);
    }
    return code;
  }

  String _equipment(String code, List<Equipment> equipment, bool arabic) {
    for (final e in equipment) {
      if (e.code == code) return e.label(arabic);
    }
    return code;
  }

  String _difficulty(int? d, L l) => switch (d) {
        1 => l.difficulty1,
        3 => l.difficulty3,
        _ => l.difficulty2,
      };
}

/// One source shared by every detail screen; the clips load from the bundle.
/// The phase picture for [exercise] at phase [index] (1..3), rendered from its
/// 3D clip. Null when the exercise has no 3D model.
String? _phaseArt(Exercise exercise, int index) {
  if (kE3dExerciseIds[exercise.slug] == null) return null;
  return 'assets/media/e3d_frames/${exercise.slug}_$index.webp';
}

class _Hero extends StatelessWidget {
  const _Hero({required this.exercise});
  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final e3dId = kE3dExerciseIds[exercise.slug];
    if (e3dId != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(Radii.card),
        child: AspectRatio(
          aspectRatio: 1.15,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Color(0xFF14151A)),
              ExercisePlayer3D(
                dataSource: e3dSource,
                exerciseId: e3dId,
                theme: kE3dTheme,
                // The player tints the worked muscles with this one colour;
                // FitEG's primary-muscle orange keeps the screen on-brand.
                accent: kE3dAccent,
                // While the model loads, a quiet plate in the player's own
                // colours. The old muscle-map drawing used to sit here and
                // flashed for a moment before the 3D model replaced it.
                loadingBuilder: (BuildContext context) => const E3dSkeleton(),
                errorBuilder: (BuildContext context, Object error) => const E3dPlaceholder(),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(Radii.pill),
                  ),
                  child: Text('3D', style: text.labelSmall?.copyWith(color: Colors.white, letterSpacing: 0.5)),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return const E3dPlaceholder();
  }

}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, this.tone, this.filled = false});
  final String label;
  final Color? tone;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final color = tone ?? scheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: filled ? color.withValues(alpha: 0.18) : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: filled ? color.withValues(alpha: 0.55) : scheme.outline),
      ),
      child: Text(
        label,
        style: text.labelMedium?.copyWith(letterSpacing: 0, color: filled ? color : scheme.onSurface),
      ),
    );
  }
}

class _PhaseCard extends StatelessWidget {
  const _PhaseCard({
    required this.index,
    required this.label,
    required this.body,
    required this.art,
    required this.arabic,
  });
  final int index;
  final String label;
  final String body;
  final String? art;
  final bool arabic;

  /// What the tile shows with no still: the same plate the hero uses, so the
  /// old pack drawings never come back on this screen.
  Widget _plate() => const E3dPlaceholderTile(size: 52, radius: 8);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(Insets.s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 74,
            decoration: BoxDecoration(
              // Line art is white, so its plate is dark in both themes; a
              // 3D still keeps a light plate.
              color: const Color(0xFF14151A),
              borderRadius: BorderRadius.circular(Radii.chip),
            ),
            child: art == null
                ? Center(child: _plate())
                : Padding(
                    padding: const EdgeInsets.all(4),
                    child: Image.asset(
                      art!,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Center(child: _plate()),
                    ),
                  ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                width: 16,
                height: 16,
                alignment: Alignment.center,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: ExerciseDetailScreen.primaryTone),
                child: Text('$index', style: text.labelSmall?.copyWith(fontSize: 9, color: Colors.black, letterSpacing: 0)),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  style: text.labelMedium?.copyWith(letterSpacing: 0, color: scheme.onSurface),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // The card grows with its text: a truncated step is worse than a
          // taller card. A phase the dataset has no line for says so with a
          // larger mark instead of leaving a blank column.
          if (body.trim().isEmpty)
            Text(
              arabic ? 'ركّز على التحكم في الحركة.' : 'Keep the movement controlled.',
              style: text.bodySmall?.copyWith(
                fontSize: 11.5,
                height: 1.45,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
              ),
            )
          else
            Text(
              body,
              style: text.bodySmall?.copyWith(fontSize: 11.5, height: 1.45),
            ),
        ],
      ),
    );
  }
}

/// A movement whose target is not a muscle. A body map would be a lie here, so
/// the card says plainly what the session trains instead of drawing nothing.
class _NoMuscleBlock extends StatelessWidget {
  const _NoMuscleBlock({required this.kind, required this.isArabic});

  final String kind;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final flexibility = kind == 'mobility';
    final title = flexibility
        ? (isArabic ? 'تمرين مرونة' : 'Flexibility work')
        : (isArabic ? 'تمرين لياقة قلبية' : 'Cardio work');
    final body = flexibility
        ? (isArabic ? 'مش بيستهدف عضلة معيّنة — بيوسّع المدى الحركي.' : 'It does not target one muscle; it widens your range of motion.')
        : (isArabic ? 'مش بيستهدف عضلة معيّنة — بيشتغل على القلب والتنفس.' : 'It does not target one muscle; it trains the heart and breathing.');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Insets.m, vertical: Insets.l),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: scheme.surface, shape: BoxShape.circle),
            child: Icon(flexibility ? LucideIcons.stretchHorizontal : LucideIcons.heartPulse,
                size: 22, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(width: Insets.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleSmall?.copyWith(color: scheme.onSurface)),
                const SizedBox(height: 2),
                Text(body, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MuscleRow extends StatelessWidget {
  const _MuscleRow({required this.tone, required this.label, required this.name});
  final Color tone;
  final String label;
  final String name;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tone,
            ),
          ),
          const SizedBox(width: 8),
          Text(label, style: text.labelMedium?.copyWith(letterSpacing: 0, color: tone)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name,
              style: text.titleSmall?.copyWith(color: scheme.onSurface),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}


/// What he lifted the last times he did this exercise, newest first: the last
/// time and his best called out, then each past workout with its date.
class _WeightHistory extends ConsumerWidget {
  const _WeightHistory({required this.exerciseId, required this.isArabic});

  final String exerciseId;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final List<ExerciseWeightEntry> history =
        ref.watch(exerciseWeightHistoryProvider(exerciseId)).asData?.value ?? const <ExerciseWeightEntry>[];
    if (history.isEmpty) {
      return Text(
        'لسه مسجلتش أوزان في التمرين ده. أول ما تسجّل مجموعة هتظهر هنا.',
        style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      );
    }
    final ExerciseWeightEntry last = history.first;
    double? best;
    for (final ExerciseWeightEntry entry in history) {
      final double? top = entry.best;
      if (top != null && (best == null || top > best)) best = top;
    }
    String date(DateTime d) => '${d.day}/${d.month}/${d.year}';
    String weight(double? w) => w == null ? '-' : (w == w.roundToDouble() ? w.toStringAsFixed(0) : w.toStringAsFixed(1));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SectionHeader(title: 'سجل الأوزان'),
        AppCard(
          padding: const EdgeInsets.all(Insets.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: _Stat(label: 'آخر مرة', value: '${weight(last.best)} كجم', note: date(last.at)),
                  ),
                  Container(width: 1, height: 36, color: scheme.outlineVariant.withValues(alpha: 0.5)),
                  Expanded(
                    child: _Stat(label: 'أفضل وزن', value: best == null ? '-' : '${weight(best)} كجم', note: '${history.length} مرة'),
                  ),
                ],
              ),
              const SizedBox(height: Insets.m),
              Text('آخر مرة: ${last.summary}', style: theme.textTheme.bodyMedium),
              const SizedBox(height: Insets.s),
              for (final ExerciseWeightEntry entry in history.skip(1).take(6))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: <Widget>[
                      Expanded(child: Text(date(entry.at), style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant))),
                      Expanded(
                        flex: 3,
                        child: Text(entry.summary, style: theme.textTheme.bodySmall),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.note});
  final String label;
  final String value;
  final String note;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Column(
      children: <Widget>[
        Text(label, style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: 0)),
        const SizedBox(height: 2),
        Text(value, style: theme.textTheme.titleMedium),
        Text(note, style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: 0)),
      ],
    );
  }
}
