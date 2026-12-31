import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/ar_num.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/motion.dart';
import '../common/ui.dart';
import 'program_detail_screen.dart';
import 'program_favorites.dart';

/// The systems he picked. More than one is allowed; the heart here removes
/// one, the same way it does on the card.
class ProgramsFavoritesScreen extends ConsumerWidget {
  const ProgramsFavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final arabic = ref.watch(settingsProvider).locale == 'ar';
    final favorites = ref.watch(programFavoritesProvider).asData?.value ?? const <String>[];
    final programs = ref.watch(programsProvider).asData?.value ?? const [];
    final picked = [
      for (final id in favorites)
        for (final p in programs)
          if (p.id == id) p,
    ];

    return AppBackground(
scene: true,
child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(arabic ? 'المفضلة' : 'Favorites')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(Insets.page, Insets.s, Insets.page, 32),
          children: [
            MicroLabel(arabic ? 'الأنظمة اللي اخترتها' : 'The systems you picked'),
            const SizedBox(height: Insets.m),
            if (picked.isEmpty)
              AppCard(
                padding: const EdgeInsets.all(Insets.l),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(LucideIcons.heart, size: 18, color: scheme.onSurfaceVariant),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(arabic ? 'لسه ما اخترتش نظام' : 'No system picked yet', style: text.titleMedium),
                        ),
                      ],
                    ),
                    const SizedBox(height: Insets.s),
                    Text(
                      arabic
                          ? 'ارجع للمكتبة ودوس على القلب اللي على أي كارت، وتقدر تختار أكتر من نظام.'
                          : 'Go back to the library and tap the heart on any card. You can pick more than one.',
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              )
            else
              for (final p in picked)
                Padding(
                  padding: const EdgeInsets.only(bottom: Insets.m),
                  child: AppCard(
                    padding: const EdgeInsets.all(Insets.m),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(Radii.field),
                      onTap: () => Navigator.of(context).push(sharedAxisRoute(ProgramDetailScreen(program: p))),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(Radii.chip),
                            child: SizedBox(
                              width: 64,
                              height: 80,
                              child: p.cover(arabic) == null
                                  ? ColoredBox(color: scheme.surfaceContainerHighest)
                                  : Image.asset(p.cover(arabic)!, fit: BoxFit.cover),
                            ),
                          ),
                          const SizedBox(width: Insets.m),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(p.name(arabic), style: text.titleMedium),
                                if (p.tagline(arabic).isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    p.tagline(arabic),
                                    style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                                  ),
                                ],
                                const SizedBox(height: 4),
                                Text(
                                  counted(
                                    p.daysCount,
                                    arabic: arabic,
                                    one: 'يوم',
                                    two: 'يومان',
                                    few: 'أيام',
                                    many: 'يومًا',
                                    englishOne: 'day',
                                    englishFew: 'days',
                                  ),
                                  style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: 0),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: Insets.s),
                          InkResponse(
                            onTap: () => ref.read(programFavoritesProvider.notifier).toggle(p.id),
                            radius: 24,
                            child: const Padding(
                              padding: EdgeInsets.all(6),
                              child: Icon(Icons.favorite, size: 20, color: Color(0xFFFF3B30)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
