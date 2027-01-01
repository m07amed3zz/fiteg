import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../core/plan/injury_safety.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/motion.dart';
import '../common/ui.dart';

/// Picks one exercise and returns its id (used while a session is running).
class ExercisePickerScreen extends ConsumerStatefulWidget {
  const ExercisePickerScreen({super.key});

  @override
  ConsumerState<ExercisePickerScreen> createState() => _ExercisePickerScreenState();
}

class _ExercisePickerScreenState extends ConsumerState<ExercisePickerScreen> {
  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final isArabic = settings.locale == 'ar';
    final text = Theme.of(context).textTheme;
    final items = ref.watch(exerciseListProvider);
    final injuries = ref.watch(onboardingProvider).asData?.value.injuries ?? const <String>{};
    final rules = rulesForInjuries(injuries);

    return Scaffold(
      appBar: AppBar(title: const Text('اختر تمرينًا')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.page, 8, Insets.page, 8),
            child: TextField(
              autofocus: false,
              onChanged: (v) => ref.read(exerciseFilterProvider.notifier).setQuery(v),
              decoration: const InputDecoration(
                hintText: 'ابحث…',
                prefixIcon: Icon(LucideIcons.search, size: 18),
              ),
            ),
          ),
          if (rules.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.page, 0, Insets.page, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.shieldAlert, size: 15, color: Theme.of(context).colorScheme.tertiary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isArabic ? rules.map((r) => r.adviceAr).join(' ') : rules.map((r) => r.adviceEn).join(' '),
                      style: text.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: items.when(
              data: (list) => ListView.separated(
                padding: const EdgeInsets.fromLTRB(Insets.page, 0, Insets.page, 24),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final Exercise e = list[i];
                  final warning = isArabic ? injuryWarningAr(e.slug, injuries) : injuryWarningEn(e.slug, injuries);
                  return AppCard(
                    padding: const EdgeInsets.symmetric(horizontal: Insets.l, vertical: Insets.m),
                    onTap: () => Navigator.of(context).pop(e.id),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e.name(isArabic), style: text.titleSmall),
                              Text(e.name(!isArabic), style: text.bodySmall),
                              // A warning, never a block: the row still adds
                              // the exercise when he taps it.
                              if (warning != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    warning,
                                    style: text.bodySmall?.copyWith(
                                      color: const Color(0xFFFFB020),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (warning != null)
                          const Icon(LucideIcons.shieldAlert, size: 18, color: Color(0xFFFFB020))
                        else
                          const Icon(LucideIcons.plus, size: 18),
                      ],
                    ),
                  );
                },
              ),
              loading: () => const SkeletonList(),
              error: (e, _) => const Center(child: Text('—')),
            ),
          ),
        ],
      ),
    );
  }
}
