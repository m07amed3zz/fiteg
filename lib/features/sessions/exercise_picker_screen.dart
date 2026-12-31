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
                  final blocked = blockedByInjuries(e, injuries);
                  return AppCard(
                    padding: const EdgeInsets.symmetric(horizontal: Insets.l, vertical: Insets.m),
                    onTap: () {
                      if (blocked) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(isArabic
                                ? 'التمرين ده مش مناسب لإصابة ${blockingRule(e, injuries)!.labelAr}.'
                                : 'Not recommended with a ${blockingRule(e, injuries)!.labelEn.toLowerCase()} injury.'),
                          ),
                        );
                        return;
                      }
                      Navigator.of(context).pop(e.id);
                    },
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.name(isArabic),
                                style: text.titleSmall?.copyWith(
                                  color: blocked ? Theme.of(context).colorScheme.onSurfaceVariant : null,
                                ),
                              ),
                              Text(e.name(!isArabic), style: text.bodySmall),
                            ],
                          ),
                        ),
                        if (blocked)
                          Icon(LucideIcons.shieldAlert, size: 18, color: Theme.of(context).colorScheme.tertiary)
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
