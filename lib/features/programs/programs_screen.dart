import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/dao/program_dao.dart';
import '../../core/format/ar_num.dart';
import '../../core/plan/injury_safety.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/motion.dart';
import '../common/ui.dart';
import 'program_detail_screen.dart';
import 'program_favorites.dart';
import 'program_photo_slider.dart';
import 'program_photos.dart';
import 'programs_favorites_screen.dart';

/// The ready-made program library: the Arabic cards in one slider and the
/// English cards in another. Each card carries a heart, and a tap zooms the
/// card before opening that system's sessions.
class ProgramsScreen extends ConsumerWidget {
  const ProgramsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final programs = ref.watch(programsProvider);
    final arabic = ref.watch(settingsProvider).locale == 'ar';
    final next = ref.watch(nextSessionProvider).asData?.value;
    final answers = ref.watch(onboardingProvider).asData?.value;
    final favorites = ref.watch(programFavoritesProvider).asData?.value ?? const <String>[];
    final note = arabic
        ? injuryNoteAr(answers?.injuries ?? const <String>{})
        : injuryNoteEn(answers?.injuries ?? const <String>{});

    return AppBackground(
scene: true,
child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(arabic ? 'البرامج' : 'Programs'),
          actions: [
            IconButton(
              tooltip: arabic ? 'المفضلة' : 'Favorites',
              onPressed: () => Navigator.of(context).push(sharedAxisRoute(const ProgramsFavoritesScreen())),
              icon: Icon(
                favorites.isEmpty ? LucideIcons.heart : Icons.favorite,
                color: favorites.isEmpty ? scheme.onSurfaceVariant : const Color(0xFFFF3B30),
              ),
            ),
            const SizedBox(width: Insets.s),
          ],
        ),
        body: programs.when(
          data: (list) {
            // One card per system: an Arabic name, a small English line under
            // it, and the length of the program. No cover carousel — the list
            // is the library.
            final own = [
              for (final p in list)
                if (p.coverAr == null && p.coverEn == null) p,
            ];
            final library = [
              for (final p in list)
                if (p.coverAr != null || p.coverEn != null) p,
            ];
            // The library takes whatever height the top of the page leaves.
            // A list that ended with the card left half the screen empty.
            return Padding(
              padding: const EdgeInsets.fromLTRB(Insets.page, Insets.s, Insets.page, Insets.s),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                SectionHeader(title: arabic ? 'برنامجي' : 'My program'),
                if (own.isNotEmpty)
                  for (final p in own)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Insets.m),
                      child: _ProgramTile(
                        program: p,
                        arabic: arabic,
                        featured: true,
                        favorite: favorites.contains(p.id),
                        onFavorite: () => ref.read(programFavoritesProvider.notifier).toggle(p.id),
                        onTap: () => Navigator.of(context)
                            .push(sharedAxisRoute(ProgramDetailScreen(program: p))),
                      ),
                    )
                else if (next != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Insets.m),
                    child: _ProgramTile(
                      program: Program(
                        id: 'next',
                        nameAr: next.name,
                        nameEn: next.name,
                        taglineAr: next.last == null ? 'أول جلسة في الترتيب.' : 'بعد: ${next.last}',
                        taglineEn: next.last == null ? 'First session in the order.' : 'After: ${next.last}',
                        coverAr: null,
                        coverEn: null,
                        daysCount: 0,
                        splitType: null,
                        isTemplate: false,
                        days: const [],
                      ),
                      arabic: arabic,
                      onTap: () {},
                    ),
                  ),
                if (note != null) ...[
                  const SizedBox(height: Insets.s),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(LucideIcons.shieldAlert, size: 15, color: scheme.tertiary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(note, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: Insets.s),
                SectionHeader(title: arabic ? 'مكتبة الأنظمة' : 'Program library'),
                // One slider for the whole library, in the language the app is
                // in: the arrows page through all twelve, and a card carries no
                // language arrows of its own. It fills the height it is given.
                Expanded(
                  child: _CoverCarousel(
                    programs: library,
                    arabic: arabic,
                    favorites: favorites,
                    onToggleFavorite: (p) => ref.read(programFavoritesProvider.notifier).toggle(p.id),
                    onOpen: (p) async => Navigator.of(context)
                        .push(sharedAxisRoute(ProgramDetailScreen(program: p))),
                  ),
                ),
              ],
              ),
            );
          },
          loading: () => const SkeletonList(),
          error: (e, _) => const Center(child: Text('—')),
        ),
      ),
    );
  }
}

/// A horizontal slider of covers. The arrows move one card at a time and the
/// page animation is the one the user asked for; the side cards sit slightly
/// smaller so the current one reads as the one in focus.
class _CoverCarousel extends StatefulWidget {
  const _CoverCarousel({
    required this.programs,
    required this.arabic,
    required this.favorites,
    required this.onToggleFavorite,
    required this.onOpen,
  });

  final List<Program> programs;
  final bool arabic;
  final List<String> favorites;
  final void Function(Program) onToggleFavorite;
  final Future<void> Function(Program) onOpen;

  @override
  State<_CoverCarousel> createState() => _CoverCarouselState();
}

class _CoverCarouselState extends State<_CoverCarousel> {
  static const double _arrow = 34;

  final PageController _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int delta) {
    final target = (_index + delta).clamp(0, widget.programs.length - 1);
    if (target == _index) return;
    _controller.animateToPage(target, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.programs.isEmpty) return const SizedBox.shrink();
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final current = widget.programs[_index.clamp(0, widget.programs.length - 1)];
    final days = current.days;
    final exerciseCount = days.fold<int>(0, (sum, d) => sum + d.exercises.length);
    return LayoutBuilder(
      builder: (context, constraints) {
        final photoCards = widget.programs.every((p) => programCardPhoto(p.id, widget.arabic) != null);
        final aspect = photoCards ? kProgramCardAspect : 0.8;
        // The card art carries its own title and day count, so its shape is
        // fixed: it takes the widest card the free height allows, and the
        // strip under it fills the rest instead of leaving the page empty.
        const double metaHeight = 92;
        const double dotsHeight = 24;
        const double buttonHeight = 52;
        // The trailing gap is part of the budget: a card that ignored it pushed
        // the block 8px past the bottom of a 360x760 phone.
        final free = (constraints.maxHeight - metaHeight - dotsHeight - buttonHeight - Insets.l - Insets.s).clamp(60.0, 2000.0);
        final cardWidth = (free * aspect) < constraints.maxWidth ? (free * aspect) : constraints.maxWidth;
        final cardHeight = cardWidth / aspect;
        // The card and its dots ride as one block, and the strip under them
        // (count + day names) anchors the foot of the page: the height the page
        // leaves is shared out evenly, so no single band sits empty.
        return Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: SizedBox(
                    width: cardWidth,
                    height: cardHeight,
                    child: Stack(
                      children: [
                        PageView.builder(
                          controller: _controller,
                          padEnds: false,
                          onPageChanged: (i) => setState(() => _index = i),
                          itemCount: widget.programs.length,
                          itemBuilder: (context, i) {
                            final p = widget.programs[i];
                            return AnimatedBuilder(
                              animation: _controller,
                              builder: (context, child) {
                                double delta;
                                if (_controller.position.hasContentDimensions) {
                                  delta = (_controller.page ?? _index.toDouble()) - i;
                                } else {
                                  delta = _index - i.toDouble();
                                }
                                final d = delta.abs().clamp(0.0, 1.0);
                                return Transform.scale(
                                  scale: 1 - 0.06 * d,
                                  child: Opacity(opacity: 1 - 0.3 * d, child: child),
                                );
                              },
                              child: _CoverCard(
                                program: p,
                                arabic: widget.arabic,
                                favorite: widget.favorites.contains(p.id),
                                onToggleFavorite: () => widget.onToggleFavorite(p),
                                onOpen: () => widget.onOpen(p),
                              ),
                            );
                          },
                        ),
                        // The arrows sit on the card's edges, so the card itself
                        // can be as wide as the screen allows.
                        PositionedDirectional(
                          start: 8,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: _Arrow(
                              icon: rtl ? LucideIcons.chevronRight : LucideIcons.chevronLeft,
                              enabled: _index > 0,
                              onTap: () => _go(-1),
                            ),
                          ),
                        ),
                        PositionedDirectional(
                          end: 8,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: _Arrow(
                              icon: rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight,
                              enabled: _index < widget.programs.length - 1,
                              onTap: () => _go(1),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              SizedBox(
                height: dotsHeight,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < widget.programs.length; i++)
                      AnimatedContainer(
                        duration: Motion.fast,
                        margin: const EdgeInsets.symmetric(horizontal: 2.5),
                        width: i == _index ? 16 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i == _index ? scheme.primary : scheme.outlineVariant,
                          borderRadius: BorderRadius.circular(Radii.pill),
                        ),
                      ),
                  ],
                ),
              ),
              ],
            ),
            SizedBox(
              height: metaHeight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 6),
                  Text(
                    widget.arabic
                        ? '${numText(days.length)} أيام · ${numText(exerciseCount)} تمرين'
                        : '${days.length} days · $exerciseCount exercises',
                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  // One row, scrolling sideways: a six-day program keeps all
                  // its day names without pushing the card off the screen.
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final day in days) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(Radii.pill),
                                border: Border.all(color: scheme.outlineVariant),
                              ),
                              child: Text(day.name, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // The band under the day names carries the one action the library
            // has: open the program on screen. Tapping the card does the same,
            // so this is a convenience, not the only way in.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.l),
              child: PressScale(
                child: SizedBox(
                  width: double.infinity,
                  height: buttonHeight,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.field)),
                      textStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    onPressed: () => widget.onOpen(current),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(widget.arabic ? 'افتح البرنامج' : 'Open program'),
                        const SizedBox(width: 6),
                        Icon(rtl ? LucideIcons.arrowLeft : LucideIcons.arrowRight, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: Insets.s),
          ],
        );
      },
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.icon, required this.enabled, required this.onTap});
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedOpacity(
      duration: Motion.fast,
      opacity: enabled ? 1 : 0.3,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(Radii.pill),
          child: Container(
            width: _CoverCarouselState._arrow,
            height: _CoverCarouselState._arrow,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
              shape: BoxShape.circle,
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Icon(icon, size: 18, color: scheme.onSurface),
          ),
        ),
      ),
    );
  }
}

/// A cover with its heart. A tap plays a short zoom and then opens the
/// program; the heart toggles without opening anything.
class _CoverCard extends StatefulWidget {
  const _CoverCard({
    required this.program,
    required this.arabic,
    required this.favorite,
    required this.onToggleFavorite,
    required this.onOpen,
  });

  final Program program;
  final bool arabic;
  final bool favorite;
  final VoidCallback onToggleFavorite;
  final Future<void> Function() onOpen;

  @override
  State<_CoverCard> createState() => _CoverCardState();
}

class _CoverCardState extends State<_CoverCard> with SingleTickerProviderStateMixin {
  late final AnimationController _zoom = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  Future<void> _tap() async {
    if (_zoom.isAnimating) return;
    await _zoom.forward(from: 0);
    if (!mounted) return;
    await widget.onOpen();
    if (!mounted) return;
    _zoom.value = 0;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cover = programCardPhoto(widget.program.id, widget.arabic) ?? widget.program.cover(widget.arabic);
    return AnimatedBuilder(
      animation: _zoom,
      builder: (context, child) {
        // A quick overshoot in, then a settle: the tap reads as a press.
        final t = _zoom.value;
        final scale = 1 + 0.07 * Curves.easeOut.transform(t < 0.6 ? t / 0.6 : (1 - t) / 0.4);
        return Transform.scale(scale: scale, child: child);
      },
      child: GestureDetector(
        onTap: _tap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Radii.card),
            border: Border.all(color: scheme.outlineVariant),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Radii.card),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (cover != null)
                  Image.asset(cover, fit: BoxFit.cover)
                else
                  ColoredBox(color: scheme.surfaceContainerHighest),
                PositionedDirectional(
                  top: Insets.s,
                  end: Insets.s,
                  child: _Heart(active: widget.favorite, onTap: widget.onToggleFavorite),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Heart extends StatelessWidget {
  const _Heart({required this.active, required this.onTap});
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: active ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Icon(
            active ? Icons.favorite : LucideIcons.heart,
            size: 18,
            color: active ? const Color(0xFFFF3B30) : Colors.white,
          ),
        ),
      ),
    );
  }
}

/// One system in the library: Arabic name, the English name as a small
/// identifying line, and how long the program runs.
class _ProgramTile extends StatelessWidget {
  const _ProgramTile({
    required this.program,
    required this.arabic,
    required this.onTap,
    this.favorite,
    this.onFavorite,
    this.featured = false,
  });

  final Program program;
  final bool arabic;
  final VoidCallback onTap;
  final bool? favorite;
  final VoidCallback? onFavorite;
  final bool featured;

  String get _length {
    final days = program.daysCount;
    final exercises = program.days.fold<int>(0, (a, d) => a + d.exercises.length);
    final daysText = days == 0
        ? ''
        : (days == 2
            ? (arabic ? 'يومان' : '2 days')
            : (arabic ? '${arDigits('$days')} أيام' : '$days days'));
    final exText = exercises == 0
        ? ''
        : (arabic ? '${arDigits('$exercises')} تمارين' : '$exercises exercises');
    return [daysText, exText].where((x) => x.isNotEmpty).join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final name = program.nameAr.isNotEmpty ? program.nameAr : program.nameEn;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Insets.l),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  arabic ? arDigits(name) : name,
                  style: (featured ? text.titleLarge : text.titleMedium)?.copyWith(color: scheme.onSurface),
                ),
                if (program.nameEn.isNotEmpty && program.nameEn != program.nameAr) ...[
                  const SizedBox(height: 2),
                  Text(program.nameEn,
                      style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: 0.2)),
                ],
                if (_length.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(_length, style: text.labelSmall?.copyWith(color: scheme.primary, letterSpacing: 0)),
                ],
              ],
            ),
          ),
          if (onFavorite != null)
            IconButton(
              onPressed: onFavorite,
              icon: Icon(
                (favorite ?? false) ? Icons.favorite : LucideIcons.heart,
                size: 18,
                color: (favorite ?? false) ? const Color(0xFFFF3B30) : scheme.onSurfaceVariant,
              ),
            ),
          Icon(LucideIcons.chevronLeft, size: 20, color: scheme.primary),
        ],
      ),
    );
  }
}
