import 'dart:convert';

import 'package:flutter/services.dart';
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

/// The core set, split the way a session uses it: holds that resist movement
/// (plank, dead bug, bird dog, carries) and movements that create it (crunch,
/// side plank, knee raises).
///
/// Loaded flexion and heavy axial loading stay out on purpose: the user has an
/// L5-S1 disc issue, so nothing here loads the spine under flexion.
class CoreDb {
  const CoreDb({required this.stability, required this.movement});
  final List<String> stability;
  final List<String> movement;
}

final coreDbProvider = FutureProvider<CoreDb>((ref) async {
  final raw = await rootBundle.loadString('assets/seed/core.json');
  final map = json.decode(raw) as Map<String, dynamic>;
  List<String> list(String key) => (map[key] as List? ?? const []).cast<String>();
  return CoreDb(stability: list('stability'), movement: list('movement'));
});

class CoreScreen extends ConsumerStatefulWidget {
  const CoreScreen({super.key});

  @override
  ConsumerState<CoreScreen> createState() => _CoreScreenState();
}

class _CoreScreenState extends ConsumerState<CoreScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);

  @override
  void initState() {
    super.initState();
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
    final arabic = ref.watch(settingsProvider).locale == 'ar';
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final core = ref.watch(coreDbProvider).asData?.value;
    final exercises = ref.watch(exerciseListProvider).asData?.value ?? const <Exercise>[];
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
                    IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded)),
                    Expanded(
                      child: Text(
                        arabic ? 'الكور' : 'Core',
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
                  Tab(text: arabic ? 'ثبات' : 'Stability'),
                  Tab(text: arabic ? 'حركة' : 'Movement'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    _list(context, arabic, core?.stability ?? const [], bySlug, true),
                    _list(context, arabic, core?.movement ?? const [], bySlug, false),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _list(BuildContext context, bool arabic, List<String> slugs, Map<String, Exercise> bySlug, bool stability) {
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
                Icon(Icons.shield_outlined, size: 18, color: scheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    arabic
                        ? 'مفيش تحميل محوري تقيل ولا انثناء محمّل هنا (مناسب لـL5-S1).'
                        : 'No heavy axial loading and no loaded flexion here (L5-S1 safe).',
                    style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant, height: 1.5),
                  ),
                ),
              ],
            ),
          );
        }
        final e = items[i - 1];
        return AppCard(
          onTap: () => Navigator.of(context).push(sharedAxisRoute(ExerciseDetailScreen(exerciseId: e.id))),
          padding: const EdgeInsets.symmetric(horizontal: Insets.m, vertical: Insets.m),
          child: Row(
            children: [
              DemoFrame(
                slug: e.slug,
                size: 56,
                fallback: Icon(Icons.accessibility_new_rounded, size: 22, color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.55)),
              ),
              const SizedBox(width: Insets.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.name(arabic), style: text.titleSmall, maxLines: 2, overflow: TextOverflow.visible),
                    const SizedBox(height: 2),
                    Text(
                      arabic ? e.nameEn : e.nameAr,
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
      },
    );
  }
}
