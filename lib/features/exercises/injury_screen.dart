import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/motion.dart';
import '../common/ui.dart';
import 'demo_db.dart';
import 'exercise_detail_screen.dart';
import 'injury_db.dart';

/// One injury, two lists: movements that fit it and movements to avoid.
///
/// The lists come from `assets/seed/injuries.json`, picked conservatively: a
/// movement that is not clearly fine sits in "avoid", never in "suitable".
class InjuryScreen extends ConsumerStatefulWidget {
  const InjuryScreen({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<InjuryScreen> createState() => _InjuryScreenState();
}

class _InjuryScreenState extends ConsumerState<InjuryScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);

  @override
  void initState() {
    super.initState();
    // Row thumbnails use the bundled clips, which sit behind a JSON index.
    DemoDb.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final arabic = settings.locale == 'ar';
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final db = ref.watch(injuryDbProvider).asData?.value;
    final exercises = ref.watch(exerciseListProvider).asData?.value ?? const <Exercise>[];
    final injury = db?.bySlug(widget.slug);

    final bySlug = {for (final e in exercises) e.slug: e};

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AppBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Insets.page, Insets.s, Insets.page, 0),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    Expanded(
                      child: Text(
                        injury?.name(arabic) ?? (arabic ? 'إصابة' : 'Injury'),
                        style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
              TabBar(
                controller: _tabs,
                labelColor: scheme.primary,
                unselectedLabelColor: scheme.onSurfaceVariant,
                indicatorColor: scheme.primary,
                tabs: [
                  Tab(text: arabic ? 'تمارين مناسبة' : 'Suitable'),
                  Tab(text: arabic ? 'تمارين تتجنبها' : 'Avoid'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    _list(context, arabic, db, injury?.suitable ?? const [], bySlug, true),
                    _list(context, arabic, db, injury?.avoid ?? const [], bySlug, false),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _list(BuildContext context, bool arabic, InjuryDb? db, List<String> slugs, Map<String, Exercise> bySlug, bool suitable) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final items = [for (final s in slugs) if (bySlug[s] != null) bySlug[s]!];
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(Insets.page, Insets.m, Insets.page, 28),
      itemCount: items.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: Insets.s),
      itemBuilder: (context, i) {
        if (i == 0) {
          return Container(
            margin: const EdgeInsets.only(bottom: Insets.s),
            padding: const EdgeInsets.all(Insets.m),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(Radii.field),
              border: Border.all(color: scheme.outline.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 18, color: scheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    db?.disclaimer(arabic) ?? '',
                    style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant, height: 1.5),
                  ),
                ),
              ],
            ),
          );
        }
        final e = items[i - 1];
        return _InjuryRow(
          exercise: e,
          arabic: arabic,
          tone: suitable ? scheme.primary : scheme.error,
          onTap: () => Navigator.of(context).push(sharedAxisRoute(ExerciseDetailScreen(exerciseId: e.id))),
        );
      },
    );
  }
}

class _InjuryRow extends StatelessWidget {
  const _InjuryRow({required this.exercise, required this.arabic, required this.tone, required this.onTap});

  final Exercise exercise;
  final bool arabic;
  final Color tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: Insets.m, vertical: Insets.m),
      child: Row(
        children: [
          DemoFrame(
            slug: exercise.slug,
            size: 56,
            fallback: Icon(Icons.accessibility_new_rounded, size: 22, color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.55)),
          ),
          const SizedBox(width: Insets.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(exercise.name(arabic), style: text.titleSmall, maxLines: 2, overflow: TextOverflow.visible),
                const SizedBox(height: 2),
                Text(
                  arabic ? exercise.nameEn : exercise.nameAr,
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_left_rounded, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}
