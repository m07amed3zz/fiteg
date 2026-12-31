import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/ar_num.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../common/app_background.dart';
import '../common/motion.dart';
import '../common/ui.dart';
import 'exercise_detail_screen.dart';
import 'exercise_list_screen.dart';
import 'muscle_map.dart';

/// Which muscles have a shape on the body figures. The rest (lats, adductors,
/// cardio, mobility) are reachable from the chips under the map.
const Set<String> kMappedMuscles = {
  'chest',
  'obliques',
  'abs',
  'biceps',
  'triceps',
  'forearms',
  'traps',
  'shoulders_front',
  'shoulders_rear',
  'upper_back',
  'lower_back',
  'glutes',
  'quads',
  'hamstrings',
  'calves',
  'abductors',
};

/// Groups that are training targets rather than muscles.
const Set<String> kNonMuscleGroups = {'cardio', 'mobility', 'abductors'};

class MuscleGroupsScreen extends ConsumerStatefulWidget {
  const MuscleGroupsScreen({super.key});

  @override
  ConsumerState<MuscleGroupsScreen> createState() => _MuscleGroupsScreenState();
}

class _MuscleGroupsScreenState extends ConsumerState<MuscleGroupsScreen> {
  String? _selected;

  void _select(String? code) => setState(() => _selected = code);

  void _openAll(Muscle muscle) {
    ref.read(exerciseFilterProvider.notifier).clearAll();
    ref.read(exerciseFilterProvider.notifier).setMuscle(muscle.code);
    Navigator.of(context).push(fadeThroughRoute(const ExerciseListScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final settings = ref.watch(settingsProvider);
    final isArabic = settings.locale == 'ar';
    final muscles = ref.watch(musclesProvider);

    return AppBackground(
scene: true,
child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(l.muscleMap)),
        body: muscles.when(
          data: (items) {
            final byCode = {for (final m in items) m.code: m};
            final chosen = _selected == null ? null : byCode[_selected];
            return ListView(
              padding: const EdgeInsets.fromLTRB(Insets.page, Insets.s, Insets.page, 32),
              children: [
                MicroLabel(l.muscleMapSubtitle),
                const SizedBox(height: Insets.m),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(Insets.m, Insets.m, Insets.m, Insets.s),
                  glow: chosen != null,
                  child: Column(
                    children: [
                      InteractiveMuscleMap(selected: _selected, onSelect: _select, height: 300),
                    ],
                  ),
                ),
                const SizedBox(height: Insets.l),
                AnimatedSwitcher(
                  duration: MediaQuery.maybeOf(context)?.disableAnimations ?? false ? Duration.zero : Motion.base,
                  switchInCurve: Motion.curve,
                  child: chosen == null
                      ? Column(
                          key: const ValueKey('hint'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SectionHeader(title: isArabic ? 'كل المجموعات' : 'All groups'),
                            const SizedBox(height: 2),
                            Text(
                              isArabic
                                  ? 'الرقم بجانب كل مجموعة هو عدد التمارين فيها.'
                                  : 'The number beside each group is how many exercises it holds.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        )
                      : _Selection(
                          key: ValueKey(chosen.code),
                          muscle: chosen,
                          isArabic: isArabic,
                          onAll: () => _openAll(chosen),
                        ),
                ),
                const SizedBox(height: Insets.s),
                Wrap(
                  spacing: Insets.s,
                  runSpacing: Insets.s,
                  children: [
                    for (final m in items.where((m) => !kNonMuscleGroups.contains(m.code)))
                      _MuscleChip(
                        isArabic: isArabic,
                        label: m.label(isArabic),
                        count: m.exerciseCount,
                        selected: m.code == _selected,
                        onTap: () => _select(m.code == _selected ? null : m.code),
                      ),
                  ],
                ),
                if (items.any((m) => kNonMuscleGroups.contains(m.code))) ...[
                  const SizedBox(height: Insets.l),
                  // Cardio, mobility and the abductors are not muscles, so they
                  // do not belong under a muscle heading.
                  Text(
                    isArabic ? 'الكارديو والمرونة' : 'Cardio and mobility',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 21),
                  ),
                  const SizedBox(height: Insets.s),
                  Wrap(
                    spacing: Insets.s,
                    runSpacing: Insets.s,
                    children: [
                      for (final m in items.where((m) => kNonMuscleGroups.contains(m.code)))
                        _MuscleChip(
                          isArabic: isArabic,
                          label: m.label(isArabic),
                          count: m.exerciseCount,
                          selected: m.code == _selected,
                          onTap: () => _select(m.code == _selected ? null : m.code),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: Insets.xl),
                if (chosen != null) ...[
                  SectionHeader(title: isArabic ? 'تمارين ${chosen.label(true)}' : '${chosen.label(false)} exercises'),
                  const SizedBox(height: Insets.s),
                  _MuscleExercises(muscle: chosen, isArabic: isArabic),
                ],
              ],
            );
          },
          loading: () => const SkeletonList(),
          error: (e, _) => ErrorState(title: l.errorTitle),
        ),
      ),
    );
  }
}

class _Selection extends StatelessWidget {
  const _Selection({super.key, required this.muscle, required this.isArabic, required this.onAll});
  final Muscle muscle;
  final bool isArabic;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(muscle.label(isArabic), style: text.headlineSmall),
              const SizedBox(height: 2),
              Text(
                exerciseCount(muscle.exerciseCount, arabic: isArabic),
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        TextButton.icon(
          onPressed: onAll,
          icon: Icon(LucideIcons.arrowLeft, size: 16, color: scheme.primary),
          label: Text(isArabic ? 'عرض الكل' : 'See all', style: text.labelLarge?.copyWith(color: scheme.primary)),
        ),
      ],
    );
  }
}

class _MuscleChip extends StatelessWidget {
  const _MuscleChip({required this.label, required this.count, required this.selected, required this.onTap, required this.isArabic});
  final bool isArabic;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: MediaQuery.maybeOf(context)?.disableAnimations ?? false ? Duration.zero : Motion.fast,
        curve: Motion.curve,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? scheme.primary.withValues(alpha: 0.16) : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(Radii.pill),
          border: Border.all(color: selected ? scheme.primary.withValues(alpha: 0.7) : scheme.outline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: text.labelMedium?.copyWith(fontSize: 13.5, letterSpacing: 0, color: selected ? scheme.primary : scheme.onSurface)),
            const SizedBox(width: 6),
            Text(numText(count), style: text.labelSmall?.copyWith(fontSize: 11.5, letterSpacing: 0, color: selected ? scheme.primary : scheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

class _MuscleExercises extends ConsumerWidget {
  const _MuscleExercises({required this.muscle, required this.isArabic});
  final Muscle muscle;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final exercises = ref.watch(muscleExercisesProvider(muscle.code));
    return exercises.when(
      data: (items) {
        if (items.isEmpty) {
          return EmptyState(icon: LucideIcons.searchX, title: isArabic ? 'لا توجد تمارين في هذه المجموعة' : 'No exercises here', body: '');
        }
        final shown = items.take(8).toList();
        return Column(
          children: [
            for (var i = 0; i < shown.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: Insets.s),
                child: Reveal(
                  animate: i < 8,
                  delay: 40 * i,
                  child: AppCard(
                    padding: const EdgeInsets.symmetric(horizontal: Insets.m, vertical: Insets.m),
                    onTap: () => Navigator.of(context).push(fadeThroughRoute(ExerciseDetailScreen(exerciseId: shown[i].id))),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [scheme.primary.withValues(alpha: 0.18), scheme.primary.withValues(alpha: 0.04)]),
                            borderRadius: BorderRadius.circular(Radii.chip),
                            border: Border.all(color: scheme.primary.withValues(alpha: 0.18)),
                          ),
                          child: shown[i].mediaPath == null
                              ? Icon(LucideIcons.dumbbell, color: scheme.primary, size: 22)
                              : Padding(
                                  padding: const EdgeInsets.all(5),
                                  child: Image.asset(
                                    shown[i].mediaPath!,
                                    fit: BoxFit.contain,
                                    color: scheme.onSurface.withValues(alpha: 0.92),
                                    colorBlendMode: BlendMode.srcIn,
                                  ),
                                ),
                        ),
                        const SizedBox(width: Insets.m),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(shown[i].name(isArabic), style: text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 2),
                              Text(
                                shown[i].name(!isArabic),
                                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        Icon(LucideIcons.chevronLeft, size: 18, color: scheme.onSurfaceVariant),
                      ],
                    ),
                  ),
                ),
              ),
            if (items.length > shown.length)
              TextButton(
                onPressed: () {
                  ref.read(exerciseFilterProvider.notifier).clearAll();
                  ref.read(exerciseFilterProvider.notifier).setMuscle(muscle.code);
                  Navigator.of(context).push(fadeThroughRoute(const ExerciseListScreen()));
                },
                child: Text(
                  isArabic
                      ? 'عرض التمارين كلها (${numText(items.length)})'
                      : 'See all ${items.length}',
                  style: text.labelLarge?.copyWith(color: scheme.primary),
                ),
              ),
          ],
        );
      },
      loading: () => const SkeletonList(rows: 3),
      error: (e, _) => ErrorState(title: l.errorTitle),
    );
  }
}
