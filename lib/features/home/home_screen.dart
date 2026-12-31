import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/dao/profile_dao.dart';
import '../../core/motion_flag.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../common/ui.dart';
import '../exercises/muscle_groups_screen.dart';
import '../common/motion.dart';
import '../programs/programs_screen.dart';
import '../sessions/session_screen.dart';
import '../../core/format/ar_num.dart';
import '../exercises/exercise_list_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final settings = ref.watch(settingsProvider);
    final isArabic = settings.locale == 'ar';
    final count = ref.watch(exerciseCountProvider);
    final muscles = ref.watch(musclesProvider);
    final scheme = Theme.of(context).colorScheme;
    final water = ref.watch(waterProvider).asData?.value ?? 0;
    final waterGoal = ref.watch(waterTargetProvider).asData?.value ?? 11;
    final macroTone = Theme.of(context).brightness == Brightness.light ? scheme.primary : Brand.amber;
    final text = Theme.of(context).textTheme;
    final nutrition = ref.watch(todayNutritionProvider);
    final eaten = nutrition.asData?.value.kcal ?? 0;
    final kcalTarget = ref.watch(targetsProvider).asData?.value.kcal ?? Targets.fallback.kcal;
    final proteinG = nutrition.asData?.value.protein ?? 0;
    final carbsG = nutrition.asData?.value.carbs ?? 0;
    final fatG = nutrition.asData?.value.fat ?? 0;
    final training = ref.watch(todayTrainingProvider);
    final active = training.asData?.value.active;
    final trained = training.asData?.value.volume ?? 0;
    final sessionCount = training.asData?.value.sessions ?? 0;
    final dateLabel = latinDigits(MaterialLocalizations.of(context).formatMediumDate(DateTime.now()));

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Insets.page, Insets.l, Insets.page, 32),
          children: [
            Reveal(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              MicroLabel(dateLabel),
              const SizedBox(height: 6),
              Text(l.homeTitle, style: text.displaySmall),
            ])),
            const SizedBox(height: Insets.xl),
            Reveal(
              delay: 40,
              child: AppCard(
                glow: true,
                gradient: Brand.heroGradient,
                padding: const EdgeInsets.all(Insets.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        MicroLabel(l.todayCalories, color: Brand.amber),
                        const Spacer(),
                      ],
                    ),
                    const SizedBox(height: Insets.l),
                    Center(
                      child: ProgressRing(
                        value: (eaten / kcalTarget).clamp(0.0, 1.0),
                        size: 184,
                        stroke: 16,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CountUp(value: eaten, style: text.displayLarge?.copyWith(fontSize: 52, color: Brand.cream)),
                            MicroLabel('من ${numText(kcalTarget)} سعرة', color: Brand.cream.withValues(alpha: 0.72)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: Insets.l),
                    // The empty state belongs to an empty day: with meals
                    // logged the ring already carries the number.
                    if (eaten <= 0) ...[
                      Center(child: Text(l.noMealsYet, style: text.titleMedium?.copyWith(color: Brand.cream), textAlign: TextAlign.center)),
                      const SizedBox(height: 4),
                      Center(
                        child: Text(
                          isArabic ? 'سجّل أول وجبة ليُحسب المجموع تلقائيًا.' : 'Log your first meal and the numbers add up for you.',
                          style: text.bodySmall?.copyWith(color: Brand.cream.withValues(alpha: 0.68)),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: Insets.l),
            Reveal(
              delay: 80,
              child: AppCard(
                padding: const EdgeInsets.symmetric(horizontal: Insets.l, vertical: Insets.m),
                child: Row(
                  children: [
                    Expanded(child: Center(child: StatTile(value: numText(proteinG), unit: l.grams, label: l.protein, color: macroTone, alignment: CrossAxisAlignment.center))),
                    Container(width: 1, height: 34, color: scheme.outlineVariant.withValues(alpha: 0.4)),
                    Expanded(child: Center(child: StatTile(value: numText(carbsG), unit: l.grams, label: l.carbs, color: Theme.of(context).brightness == Brightness.light ? const Color(0xFF2C7A57) : Brand.sage, alignment: CrossAxisAlignment.center))),
                    Container(width: 1, height: 34, color: scheme.outlineVariant.withValues(alpha: 0.4)),
                    Expanded(child: Center(child: StatTile(value: numText(fatG), unit: l.grams, label: l.fat, color: macroTone, alignment: CrossAxisAlignment.center))),
                  ],
                ),
              ),
            ),
            // One optional nudge, only when the setting is on, the day is
            // nearly over and the water is still short.
            if ((ref.watch(notifPrefsProvider).asData?.value.water ?? false) &&
                !(ref.watch(notifPrefsProvider).asData?.value.quietAt(DateTime.now().hour * 60 + DateTime.now().minute) ?? false) &&
                DateTime.now().hour >= 20 &&
                waterGoal > 0 &&
                water < (waterGoal * 0.6).round())
              Padding(
                padding: const EdgeInsets.only(top: Insets.l),
                child: Container(
                  padding: const EdgeInsets.all(Insets.m),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4FA8DC).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(Radii.card),
                    border: Border.all(color: const Color(0xFF4FA8DC).withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.droplet, size: 18, color: Color(0xFF4FA8DC)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isArabic
                              ? 'المية ناقصة النهارده: ${numText(water)} من ${numText(waterGoal)} كوب'
                              : 'Water is short today: $water of $waterGoal glasses',
                          style: text.bodySmall?.copyWith(color: scheme.onSurface),
                        ),
                      ),
                      TextButton(
                        onPressed: () => ref.read(waterProvider.notifier).addGlass(),
                        child: Text(isArabic ? 'أضف كوب' : 'Add'),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: Insets.xl),
            Reveal(
              delay: 120,
              child: Row(
                children: [
                  Expanded(
                    child: _WaterCard(water: water, goal: waterGoal, isArabic: isArabic),
                  ),
                  const SizedBox(width: Insets.m),
                  Expanded(
                    child: AppCard(
                      padding: const EdgeInsets.all(Insets.l),
                      onTap: () async {
                        final active = training.asData?.value.active;
                        if (active != null) {
                          await Navigator.of(context).push(sharedAxisRoute(SessionScreen(sessionId: active.id)));
                          ref.invalidate(todayTrainingProvider);
                          return;
                        }
                        await Navigator.of(context).push(sharedAxisRoute(const ProgramsScreen()));
                        ref.invalidate(todayTrainingProvider);
                      },
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        IconBadge(icon: LucideIcons.dumbbell),
                        const SizedBox(height: Insets.m),
                        Text(l.todayWorkout, style: text.titleSmall),
                        const SizedBox(height: 2),
                        Text(
                          active != null
                              ? 'كمّل الجلسة · ${active.totalSets} مجموعة'
                              : (trained > 0 ? '${numText(trained)} كجم في $sessionCount جلسة' : l.noSessionYet),
                          style: text.bodySmall,
                        ),
                        const SizedBox(height: Insets.s),
                        _CardAction(
                          label: active != null
                              ? (isArabic ? 'كمّل الجلسة' : 'Resume')
                              : (isArabic ? 'ابدأ تمرين' : 'Start workout'),
                          icon: LucideIcons.play,
                          onTap: () async {
                            if (active != null) {
                              await Navigator.of(context).push(sharedAxisRoute(SessionScreen(sessionId: active.id)));
                            } else {
                              await Navigator.of(context).push(sharedAxisRoute(const ProgramsScreen()));
                            }
                            ref.invalidate(todayTrainingProvider);
                          },
                        ),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Insets.xl),
            SectionHeader(title: isArabic ? 'التمارين' : 'Exercises'),
            Reveal(
              delay: 160,
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconBadge(icon: LucideIcons.bookOpen),
                        const SizedBox(width: Insets.m),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l.exerciseLibrary, style: text.titleMedium),
                              const SizedBox(height: 2),
                              count.when(
                                data: (c) => MicroLabel(l.localeName == 'ar'
                                    ? '${numText(c)} تمرين، ${numText(muscles.asData?.value.length ?? 0)} عضلة'
                                    : l.libraryStats(c, muscles.asData?.value.length ?? 0)),
                                loading: () => MicroLabel(l.loading),
                                error: (_, _) => MicroLabel(l.errorTitle),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Insets.l),
                    // Same primary button as every other screen: the glow
                    // variant carried an offset shadow that read as a second
                    // hard-edged band under the pill.
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).push(sharedAxisRoute(const ExerciseListScreen())),
                      icon: const Icon(Icons.fitness_center_rounded, size: 20),
                      label: Text(isArabic ? 'تصفّح مكتبة التمارين' : 'Browse the exercise library'),
                    ),
                    const SizedBox(height: Insets.s),
                    TextButton.icon(
                      style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                      onPressed: () => Navigator.of(context).push(sharedAxisRoute(const MuscleGroupsScreen())),
                      icon: Icon(LucideIcons.accessibility, size: 18, color: scheme.primary),
                      label: Text(l.muscleMapCard, style: text.labelLarge?.copyWith(color: scheme.primary)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The one thing each home card can do, so neither reads as a dead end.
class _CardAction extends StatelessWidget {
  const _CardAction({required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Material(
      color: scheme.primary.withValues(alpha: 0.12),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: scheme.primary),
              const SizedBox(width: 6),
              Text(label, style: text.labelLarge?.copyWith(color: scheme.primary)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A 44 px tap target with the icon inside, so the water counter can be worked
/// with a thumb without opening anything.
class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.icon, required this.tone, required this.onTap, required this.semanticLabel});

  final IconData icon;
  final Color tone;
  final VoidCallback? onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tone.withValues(alpha: enabled ? 0.14 : 0.06),
              border: Border.all(color: tone.withValues(alpha: enabled ? 0.35 : 0.15)),
            ),
            child: Icon(icon, size: 22, color: enabled ? tone : scheme.onSurfaceVariant.withValues(alpha: 0.4)),
          ),
        ),
      ),
    );
  }
}

/// The water card: the glass level rises as a slow liquid wave behind a big
/// litre figure, with the day's goal underneath. The motion is one transform
/// on a custom painter, it stops for reduced motion, and the number is read
/// from the same water state the rest of the app uses.
class _WaterCard extends StatefulWidget {
  const _WaterCard({required this.water, required this.goal, required this.isArabic});
  final int water;
  final int goal;
  final bool isArabic;

  @override
  State<_WaterCard> createState() => _WaterCardState();
}

class _WaterCardState extends State<_WaterCard> with SingleTickerProviderStateMixin {
  late final AnimationController _wave =
      AnimationController(vsync: this, duration: const Duration(seconds: 5))..repeat();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MotionFlag.freeze || (MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    if (reduce) {
      _wave.stop();
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final isDark = scheme.brightness == Brightness.dark;
    final left = (widget.goal - widget.water).clamp(0, 99);
    final water = Color(0xFF4FA8DC);

    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.card),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [Color(0xFF12161B), Color(0xFF0A0D11)]
                : const [Color(0xFFFFFFFF), Color(0xFFEAF3F9)],
          ),
          border: Border.all(color: water.withValues(alpha: 0.25)),
          borderRadius: BorderRadius.circular(Radii.card),
        ),
        child: SizedBox(
          height: 196,
          child: TweenAnimationBuilder<double>(
            // The level travels to the new count instead of jumping: the same
            // liquid move for a glass added and for a glass taken back.
            tween: Tween<double>(begin: 0, end: widget.water.toDouble()),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (context, animated, _) {
              final level = widget.goal <= 0 ? 0.0 : (animated / widget.goal).clamp(0.0, 1.0);
              final litres = (animated * 250) / 1000;
              return Stack(
                children: [
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _wave,
                      builder: (context, _) => CustomPaint(
                        painter: _WavePainter(
                          level: level,
                          phase: _wave.isAnimating ? _wave.value : 0.35,
                          color: water,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(Insets.l),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.water >= widget.goal
                              ? (widget.isArabic ? 'وصلت هدف اليوم' : 'Goal reached')
                              : (widget.isArabic
                                  ? 'فاضل ${numText(left)} أكواب'
                                  : '$left glasses to go'),
                          style: text.labelSmall?.copyWith(
                            color: isDark ? scheme.onSurfaceVariant : const Color(0xFF33617B),
                            letterSpacing: 0,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          ltrify('${litres.toStringAsFixed(2)} L'),
                          style: text.headlineMedium?.copyWith(
                            // Dark ink on the pale blue card: white on #EAF3F9
                            // is unreadable in the light theme.
                            color: isDark ? scheme.onSurface : const Color(0xFF0E3A52),
                            fontWeight: FontWeight.w700,
                            height: 1,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.isArabic
                              ? 'من ${(widget.goal * 250 / 1000).toStringAsFixed(1)} لتر'
                              : ltrify('of ${(widget.goal * 250 / 1000).toStringAsFixed(1)} L'),
                          style: text.bodySmall?.copyWith(
                            color: isDark ? scheme.onSurfaceVariant : const Color(0xFF33617B),
                          ),
                        ),
                        const SizedBox(height: Insets.m),
                        Row(
                          children: [
                            _GlassButton(
                              icon: LucideIcons.minus,
                              tone: scheme.onSurfaceVariant,
                              semanticLabel: widget.isArabic ? 'أنقص كوب ماء' : 'Remove a glass',
                              onTap: widget.water <= 0
                                  ? null
                                  : () => ProviderScope.containerOf(context).read(waterProvider.notifier).removeGlass(),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton.tonal(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 44),
                                  padding: EdgeInsets.zero,
                                  backgroundColor: water.withValues(alpha: isDark ? 0.26 : 0.18),
                                  foregroundColor: isDark ? const Color(0xFFBFE3F7) : const Color(0xFF11506F),
                                ),
                                onPressed: () =>
                                    ProviderScope.containerOf(context).read(waterProvider.notifier).addGlass(),
                                child: Text(
                                  widget.isArabic ? '+ كوب' : '+ glass',
                                  style: text.labelLarge?.copyWith(
                                    color: isDark ? const Color(0xFFBFE3F7) : const Color(0xFF11506F),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Two offset sine waves clipped to the current level: enough to read as water
/// without a shader or an extra image.
class _WavePainter extends CustomPainter {
  _WavePainter({required this.level, required this.phase, required this.color});
  final double level;
  final double phase;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (level <= 0) return;
    final top = size.height * (1 - level);
    final paint = Paint()..color = color.withValues(alpha: 0.30);
    final path = Path()..moveTo(0, top);
    for (var x = 0.0; x <= size.width; x += 2) {
      final y = top +
          (6 * (1 - level) + 4) *
              math.sin((x / size.width) * 2 * math.pi * 1.4 + phase * 2 * math.pi);
      path.lineTo(x, y);
    }
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();
    canvas.drawPath(path, paint);

    final crest = Paint()..color = color.withValues(alpha: 0.55);
    final line = Path();
    for (var x = 0.0; x <= size.width; x += 2) {
      final y = top +
          (6 * (1 - level) + 4) *
              math.sin((x / size.width) * 2 * math.pi * 1.4 + phase * 2 * math.pi);
      if (x == 0) {
        line.moveTo(x, y);
      } else {
        line.lineTo(x, y);
      }
    }
    canvas.drawPath(line, crest..style = PaintingStyle.stroke..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.level != level || old.phase != phase || old.color != color;
}
