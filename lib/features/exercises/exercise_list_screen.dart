import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../core/format/ar_num.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../common/ui.dart';
import 'demo_db.dart';
import 'exercise_detail_screen.dart';
import 'core_screen.dart';
import 'injury_db.dart';
import 'library_scope.dart';
import 'injury_screen.dart';
import 'muscle_groups_screen.dart';
import '../common/motion.dart';
import '../programs/programs_screen.dart';

class ExerciseListScreen extends ConsumerStatefulWidget {
  const ExerciseListScreen({super.key});

  @override
  ConsumerState<ExerciseListScreen> createState() => _ExerciseListScreenState();
}

class _ExerciseListScreenState extends ConsumerState<ExerciseListScreen> {
  final _searchController = TextEditingController();

  /// True while the list is moving: the row models hold their pose so a flick
  /// stays smooth, and they pick the movement up again when it settles.
  bool _scrolling = false;
  Timer? _settle;

  void _onScroll(ScrollNotification n) {
    if (n is! ScrollStartNotification && n is! ScrollUpdateNotification) return;
    if (!_scrolling) setState(() => _scrolling = true);
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 220), () {
      if (mounted) setState(() => _scrolling = false);
    });
  }

  @override
  void dispose() {
    _settle?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final settings = ref.watch(settingsProvider);
    final isArabic = settings.locale == 'ar';
    final filter = ref.watch(exerciseFilterProvider);
    final exercises = ref.watch(exerciseListProvider);
    final muscles = ref.watch(musclesProvider).asData?.value ?? const <Muscle>[];
    final equipment = ref.watch(equipmentProvider).asData?.value ?? const <Equipment>[];
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.page, Insets.m, Insets.page, Insets.s),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        exercises.maybeWhen(
                          data: (items) => MicroLabel(exerciseCount(items.length, arabic: l.localeName == 'ar')),
                          orElse: () => MicroLabel(l.libraryShort),
                        ),
                        const SizedBox(height: 4),
                        Text(l.tabExercises, style: text.displaySmall),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: () => Navigator.of(context).push(sharedAxisRoute(const MuscleGroupsScreen())),
                    icon: Icon(LucideIcons.accessibility, size: 18, color: scheme.primary),
                    label: Text(
                      isArabic ? 'الخريطة' : 'Map',
                      style: text.labelLarge?.copyWith(color: scheme.primary),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.page),
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onChanged: (v) => ref.read(exerciseFilterProvider.notifier).setQuery(v),
                decoration: InputDecoration(
                  hintText: l.searchExercises,
                  prefixIcon: Icon(LucideIcons.search, size: 20, color: scheme.onSurfaceVariant),
                  suffixIcon: filter.query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(LucideIcons.x, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            ref.read(exerciseFilterProvider.notifier).setQuery('');
                          },
                        ),
                ),
              ),
            ),
            SizedBox(
              height: 64,
              child: ShaderMask(
                // A fade at the trailing edge says the strip keeps going.
                shaderCallback: (rect) => LinearGradient(
                  // Fade the far edge of the strip, which is the left one in
                  // Arabic: the first chips must stay fully readable.
                  begin: rtl ? Alignment.centerRight : Alignment.centerLeft,
                  end: rtl ? Alignment.centerLeft : Alignment.centerRight,
                  colors: const [Colors.black, Colors.black, Colors.transparent],
                  stops: const [0.0, 0.93, 1.0],
                ).createShader(rect),
                blendMode: BlendMode.dstIn,
                child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Insets.page - 4, vertical: 8),
                children: [
                  _pill(
                    label: l.favorites,
                    icon: Icons.favorite_rounded,
                    selected: filter.onlyFavorites,
                    onTap: () => ref.read(exerciseFilterProvider.notifier).toggleFavoritesOnly(),
                  ),
                  _pill(
                    label: isArabic ? 'أنظمة التمارين' : 'Training systems',
                    icon: LucideIcons.calendarDays,
                    selected: false,
                    // Opens the program library itself, the screen the «البرامج»
                    // tab shows, so the systems are one tap from the list.
                    onTap: () => Navigator.of(context).push(sharedAxisRoute(const ProgramsScreen())),
                  ),
                  _picker(
                    context,
                    icon: LucideIcons.dumbbell,
                    label: l.filterMuscles,
                    value: filter.muscleCode == null ? null : muscles.where((m) => m.code == filter.muscleCode).map((m) => m.label(isArabic)).firstOrNull,
                    options: muscles.map((m) => (m.code, m.label(isArabic))).toList(),
                    onSelected: (v) => ref.read(exerciseFilterProvider.notifier).setMuscle(v),
                  ),
                  _picker(
                    context,
                    icon: LucideIcons.wrench,
                    label: l.filterEquipment,
                    value: filter.equipmentCode == null ? null : equipment.where((e) => e.code == filter.equipmentCode).map((e) => e.label(isArabic)).firstOrNull,
                    options: equipment.map((e) => (e.code, e.label(isArabic))).toList(),
                    onSelected: (v) => ref.read(exerciseFilterProvider.notifier).setEquipment(v),
                  ),
                  _picker(
                    context,
                    icon: LucideIcons.gauge,
                    label: l.filterDifficulty,
                    value: filter.difficulty == null
                        ? null
                        : switch (filter.difficulty) { 1 => l.difficulty1, 3 => l.difficulty3, _ => l.difficulty2 },
                    options: [(1, l.difficulty1), (2, l.difficulty2), (3, l.difficulty3)].map((e) => ('${e.$1}', e.$2)).toList(),
                    onSelected: (v) => ref.read(exerciseFilterProvider.notifier).setDifficulty(v == null ? null : int.parse(v)),
                  ),
                  _pill(
                    label: isArabic ? 'الكور' : 'Core',
                    icon: LucideIcons.target,
                    selected: false,
                    onTap: () => Navigator.of(context).push(sharedAxisRoute(const CoreScreen())),
                  ),
                  _pill(
                    label: isArabic ? 'الإصابات' : 'Injuries',
                    icon: LucideIcons.bandage,
                    selected: false,
                    onTap: () => _openInjuries(context, isArabic),
                  ),
                  if (filter.muscleCode != null || filter.equipmentCode != null || filter.difficulty != null || filter.onlyFavorites)
                    _pill(label: l.all, icon: Icons.refresh_rounded, selected: false, onTap: () => ref.read(exerciseFilterProvider.notifier).clearAll()),
                ],
              ),
              ),
            ),
            Expanded(
              child: exercises.when(
                data: (items) {
                  if (items.isEmpty) {
                    return EmptyState(icon: Icons.search_off_rounded, title: l.noResults, body: l.searchExercises);
                  }
                  return NotificationListener<ScrollNotification>(
                    onNotification: (n) {
                      _onScroll(n);
                      return false;
                    },
                    child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(Insets.page, Insets.s, Insets.page, 28),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: Insets.s),
                    itemBuilder: (context, i) => Reveal(
                      animate: animatesRow(context, i),
                      delay: animatesRow(context, i) ? (i * 40).clamp(0, 200) : 0,
                      child: _ExerciseCard(
                      exercise: items[i],
                      isArabic: isArabic,
                      muscleLabel: _muscleLabel(items[i].primaryMuscle, muscles, isArabic),
                      onToggleFavorite: () async {
                        await ref.read(exerciseDaoProvider).setFavorite(items[i].id, !items[i].isFavorite);
                        ref.invalidate(exerciseListProvider);
                        ref.invalidate(exerciseByIdProvider(items[i].id));
                      },
                      onTap: () => Navigator.of(context).push(sharedAxisRoute(ExerciseDetailScreen(exerciseId: items[i].id))),
                      playing: !_scrolling,
                    )),
                  ),
                  );
                },
                loading: () => const SkeletonList(),
                error: (error, _) => ErrorState(title: l.errorTitle),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openInjuries(BuildContext context, bool isArabic) async {
    final db = await ref.read(injuryDbProvider.future);
    if (!context.mounted) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.card))),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.page, 0, Insets.page, Insets.s),
              child: Text(
                isArabic ? 'اختر الإصابة' : 'Pick an injury',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
            ),
            // Only the injuries that still have something to offer from the
            // library the app shows; an empty list would be a dead end.
            for (final i in db.injuries.where((Injury i) => i.suitable.any(inLibrary)))
              ListTile(
                title: Text(i.name(isArabic)),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: () => Navigator.of(ctx).pop(i.slug),
              ),
          ],
        ),
      ),
    );
    if (picked != null && context.mounted) {
      await Navigator.of(context).push(sharedAxisRoute(InjuryScreen(slug: picked)));
    }
  }

  Widget _pill({required String label, required IconData icon, required bool selected, required VoidCallback onTap}) =>
      _FilterPill(label: label, icon: icon, selected: selected, onTap: onTap);

  Widget _picker(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String? value,
    required List<(String, String)> options,
    required ValueChanged<String?> onSelected,
  }) {
    final selected = value != null;
    return _FilterPill(
      icon: icon,
      label: selected ? '$label: $value' : label,
      selected: selected,
      onTap: () async {
        final picked = await showModalBottomSheet<String?>(
          context: context,
          showDragHandle: true,
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.card))),
          builder: (ctx) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 12),
              children: [
                ListTile(leading: const Icon(Icons.clear_rounded), title: Text(L.of(context).all), onTap: () => Navigator.of(ctx).pop(null)),
                for (final o in options)
                  ListTile(
                    title: Text(o.$2),
                    selected: o.$1 == value,
                    onTap: () => Navigator.of(ctx).pop(o.$1),
                  ),
              ],
            ),
          ),
        );
        if (picked != null || selected) onSelected(picked);
      },
    );
  }

  String _muscleLabel(String code, List<Muscle> muscles, bool isArabic) {
    for (final m in muscles) {
      if (m.code == code) return m.label(isArabic);
    }
    return code;
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({
    required this.exercise,
    required this.isArabic,
    required this.muscleLabel,
    required this.onToggleFavorite,
    required this.onTap,
    this.playing = true,
  });
  final Exercise exercise;
  final bool isArabic;
  final String muscleLabel;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTap;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: Insets.m, vertical: Insets.m),
      child: Row(
        children: [
          // One frame for every row, always from a 3D model. An exercise with
          // no model of its own falls back to the muscle map, which is honest
          // and deliberate: never a white icon and never 2D line art next to
          // rows that show the model.
          DemoFrame(slug: exercise.slug, size: 62, playing: playing),
          const SizedBox(width: Insets.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exercise.name(isArabic),
                  style: text.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.visible,
                ),
                const SizedBox(height: 2),
                Text(
                  // Muscle first, then the English name: one order on every
                  // row, so the two never swap places between cards.
                  ltrify('$muscleLabel · ${exercise.name(!isArabic)}'),
                  style: text.bodySmall,
                  maxLines: 2,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onToggleFavorite,
            icon: Icon(
              exercise.isFavorite ? LucideIcons.heart : LucideIcons.heart,
              color: exercise.isFavorite ? Brand.amberDeep : scheme.onSurfaceVariant,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }
}

/// A filter control with a real 48dp target: the Material chips measured 32dp
/// and put their label above the icon's centre.
class _FilterPill extends StatelessWidget {
  const _FilterPill({required this.label, required this.icon, required this.selected, required this.onTap});
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Material(
        color: selected ? scheme.primary.withValues(alpha: 0.14) : scheme.surfaceContainerHigh,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? scheme.primary.withValues(alpha: 0.55) : scheme.outline),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 17, color: selected ? scheme.primary : scheme.onSurfaceVariant),
                const SizedBox(width: 7),
                Text(
                  label,
                  style: text.labelMedium?.copyWith(
                    letterSpacing: 0,
                    color: selected ? scheme.primary : scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
