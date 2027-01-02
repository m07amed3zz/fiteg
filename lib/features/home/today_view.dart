import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db/dao/profile_dao.dart';
import '../../core/format/ar_num.dart';
import '../../core/motion_flag.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../common/motion.dart';
import 'calorie_arc.dart';
import '../common/ui.dart';
import '../exercises/exercise_list_screen.dart';
import '../nutrition/add_food_flow.dart';
import '../nutrition/food_sheet.dart';
import '../exercises/muscle_groups_screen.dart';
import '../programs/programs_screen.dart';
import '../sessions/session_screen.dart';

/// The home screen "اليوم", drawn as counters: one gauge for the day's
/// calories with the three macros under it, the water counter as the biggest
/// block on the page, the exercise library's two counts, and today's workout.
///
/// Every figure on it is read from the app's own data: the calorie and macro
/// targets come from the profile through `computeTargets`, the water goal from
/// the profile's weight, and the library counts from the exercises that are
/// actually in the library. When the profile is still empty the numbers are the
/// fallback ones, and the card says so instead of presenting them as his.
class TodayView extends ConsumerWidget {
  const TodayView({super.key, this.onOpenProfile});

  /// Where the "set your weight" hint goes. Null in a capture.
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final isArabic = ref.watch(settingsProvider).locale == 'ar';
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    final profile = ref.watch(profileProvider).asData?.value ?? const Profile();
    final targets = ref.watch(targetsProvider).asData?.value ?? Targets.fallback;
    final nutrition = ref.watch(todayNutritionProvider).asData?.value;
    final water = ref.watch(waterProvider).asData?.value ?? 0;
    final waterGoal = ref.watch(waterTargetProvider).asData?.value ?? 11;
    final training = ref.watch(todayTrainingProvider).asData?.value;
    final libraryCount = ref.watch(exerciseCountProvider).asData?.value ?? 0;
    final muscleCount = ref.watch(musclesProvider).asData?.value.length ?? 0;

    final eaten = nutrition?.kcal ?? 0;
    final provisional = !profile.isComplete;
    final dateLabel = latinDigits(MaterialLocalizations.of(context).formatMediumDate(DateTime.now()));

    return ListView(
      padding: const EdgeInsets.fromLTRB(Insets.page, Insets.l, Insets.page, 32),
      children: [
        Reveal(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MicroLabel(dateLabel),
              const SizedBox(height: 6),
              Text(l.homeTitle, style: text.displaySmall),
            ],
          ),
        ),
        const SizedBox(height: Insets.xl),

        // The day's calories, as one gauge with the macros under it.
        Reveal(
          delay: 40,
          child: AppCard(
            glow: true,
            gradient: Brand.heroGradient,
            padding: const EdgeInsets.all(Insets.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    MicroLabel(l.todayCalories, color: Brand.amber),
                    const Spacer(),
                    MicroLabel(
                      provisional ? (isArabic ? 'هدف مبدئي' : 'Provisional target') : '${numText(targets.kcal.round())} ${isArabic ? "سعرة" : "kcal"}',
                      color: Brand.cream.withValues(alpha: 0.66),
                    ),
                  ],
                ),
                const SizedBox(height: Insets.s),
                Center(
                  child: CalorieArc(
                    value: eaten,
                    target: targets.kcal,
                    size: 196,
                    thickness: 14,
                    previewBurst: true,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CountUp(
                          value: eaten,
                          style: text.displayLarge?.copyWith(fontSize: 46, color: Brand.cream, height: 1.0),
                        ),
                        const SizedBox(height: 2),
                        MicroLabel(
                          isArabic ? 'من ${numText(targets.kcal.round())} سعرة' : 'of ${numText(targets.kcal.round())} kcal',
                          color: Brand.cream.withValues(alpha: 0.7),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Brand.amber.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(Radii.pill),
                            border: Border.all(color: Brand.amber.withValues(alpha: 0.42)),
                          ),
                          child: Text(
                            isArabic
                                ? 'متبقي ${numText(math.max(targets.kcal - eaten, 0).round())} سعرة'
                                : '${numText(math.max(targets.kcal - eaten, 0).round())} kcal left',
                            style: text.labelSmall?.copyWith(color: Brand.amber, letterSpacing: 0),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (eaten <= 0) ...[
                  const SizedBox(height: Insets.xs),
                  Center(
                    child: Text(
                      isArabic ? 'سجّل أول وجبة ليُحسب المجموع تلقائيًا.' : 'Log your first meal and the numbers add up for you.',
                      style: text.bodySmall?.copyWith(color: Brand.cream.withValues(alpha: 0.68)),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
                const SizedBox(height: Insets.m),
                SparkBar(
                  label: l.protein,
                  value: nutrition?.protein ?? 0,
                  target: targets.proteinG,
                  color: Brand.amber,
                  unit: l.grams,
                  caption: '${numText(nutrition?.protein ?? 0)} ${l.ofTarget} ${numText(targets.proteinG)} ${l.grams}',
                  previewBurst: true,
                ),
                const SizedBox(height: Insets.m),
                SparkBar(
                  label: l.carbs,
                  value: nutrition?.carbs ?? 0,
                  target: targets.carbsG,
                  color: Brand.sage,
                  unit: l.grams,
                  caption: '${numText(nutrition?.carbs ?? 0)} ${l.ofTarget} ${numText(targets.carbsG)} ${l.grams}',
                  previewBurst: true,
                ),
                const SizedBox(height: Insets.m),
                SparkBar(
                  label: l.fat,
                  value: nutrition?.fat ?? 0,
                  target: targets.fatG,
                  color: const Color(0xFFE9703C),
                  unit: l.grams,
                  caption: '${numText(nutrition?.fat ?? 0)} ${l.ofTarget} ${numText(targets.fatG)} ${l.grams}',
                  previewBurst: true,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Insets.l),

        // Logging a meal, one tap from the counters it feeds. Both buttons run
        // the same flow the nutrition screen runs: the camera proposes dishes
        // from the app's own food table, the manual sheet searches it, and both
        // land in the meal this hour belongs to.
        Reveal(
          delay: 70,
          child: AppCard(
            padding: const EdgeInsets.all(Insets.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isArabic ? 'يمكنك إضافة الوجبات لاحتساب القيمة الغذائية' : 'Add your meals to count the nutrition',
                  style: text.titleSmall,
                ),
                const SizedBox(height: Insets.m),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: () async {
                            await addFoodToSlot(context, ref, slot: mealSlotNow(), camera: true);
                          },
                          icon: const Icon(LucideIcons.camera, size: 20),
                          label: Text(isArabic ? 'إضافة بالكاميرا' : 'Camera', maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ),
                    const SizedBox(width: Insets.m),
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await addFoodToSlot(context, ref, slot: mealSlotNow(), camera: false);
                          },
                          icon: Icon(LucideIcons.hand, size: 20, color: scheme.primary),
                          label: Text(isArabic ? 'إضافة يدوية' : 'Manual', maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Insets.l),

        // The biggest block on the page: the water counter.
        Reveal(
          delay: 90,
          child: SizedBox(
            height: 196,
            child: _WaterBlock(water: water, goal: waterGoal, isArabic: isArabic),
          ),
        ),
        const SizedBox(height: Insets.l),

        // The exercise library, as its two real counts.
        Reveal(
          delay: 130,
          child: AppCard(
            padding: const EdgeInsets.all(Insets.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconBadge(icon: LucideIcons.bookOpen),
                    const SizedBox(width: Insets.m),
                    Text(l.exerciseLibrary, style: text.titleMedium),
                  ],
                ),
                const SizedBox(height: Insets.m),
                Row(
                  children: [
                    Expanded(child: _Counter(value: libraryCount, label: isArabic ? 'تمرين' : 'exercises')),
                    Container(width: 1, height: 34, color: scheme.outlineVariant.withValues(alpha: 0.5)),
                    Expanded(child: _Counter(value: muscleCount, label: isArabic ? 'عضلة' : 'muscles')),
                  ],
                ),
                const SizedBox(height: Insets.m),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => Navigator.of(context).push(sharedAxisRoute(const ExerciseListScreen())),
                        icon: const Icon(Icons.fitness_center_rounded, size: 18),
                        label: Text(isArabic ? 'تصفّح المكتبة' : 'Browse'),
                      ),
                    ),
                    const SizedBox(width: Insets.s),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: OutlinedButton(
                          // No icon: with one, the label wrapped onto two lines
                          // in a half-width button.
                          onPressed: () => Navigator.of(context).push(sharedAxisRoute(const MuscleGroupsScreen())),
                          child: Text(l.muscleMapCard, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Insets.l),

        // Today's workout: the smallest block, because it is one action.
        Reveal(
          delay: 170,
          child: AppCard(
            padding: const EdgeInsets.all(Insets.l),
            onTap: () async {
              final active = training?.active;
              if (active != null) {
                await Navigator.of(context).push(sharedAxisRoute(SessionScreen(sessionId: active.id)));
                return;
              }
              await Navigator.of(context).push(sharedAxisRoute(const ProgramsScreen()));
            },
            child: Row(
              children: [
                IconBadge(icon: LucideIcons.dumbbell),
                const SizedBox(width: Insets.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.todayWorkout, style: text.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        training?.active != null
                            ? (isArabic ? 'كمّل الجلسة · ${training!.active!.totalSets} مجموعة' : 'Resume · ${training!.active!.totalSets} sets')
                            : ((training?.sets ?? 0) > 0
                                ? (isArabic ? '${numText(training!.sets)} مجموعة النهارده' : '${numText(training!.sets)} sets today')
                                : l.noSessionYet),
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Insets.s),
                _PillAction(
                  label: training?.active != null ? (isArabic ? 'كمّل' : 'Resume') : (isArabic ? 'ابدأ' : 'Start'),
                  icon: LucideIcons.play,
                  onTap: () async {
                    final active = training?.active;
                    if (active != null) {
                      await Navigator.of(context).push(sharedAxisRoute(SessionScreen(sessionId: active.id)));
                      return;
                    }
                    await Navigator.of(context).push(sharedAxisRoute(const ProgramsScreen()));
                  },
                ),
              ],
            ),
          ),
        ),

        if (provisional) ...[
          const SizedBox(height: Insets.l),
          // The numbers above are the fallback ones until he gives his weight,
          // height and birth date, so the page says it instead of pretending.
          Reveal(
            delay: 200,
            child: AppCard(
              color: scheme.primary.withValues(alpha: 0.08),
              onTap: onOpenProfile,
              child: Row(
                children: [
                  Icon(LucideIcons.info, size: 18, color: scheme.primary),
                  const SizedBox(width: Insets.s),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'الأرقام دي مبدئية. حط وزنك وطولك وسنك وتبقى محسوبة على جسمك.'
                          : 'These numbers are provisional. Set your weight, height and birth date to compute them for you.',
                      style: text.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// One count with its name under it, so a pair of numbers reads as two facts.
class _Counter extends StatelessWidget {
  const _Counter({required this.value, required this.label});
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        CountUp(value: value.toDouble(), style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        MicroLabel(label),
      ],
    );
  }
}

/// The action at the end of a card, sized for a thumb.
class _PillAction extends StatelessWidget {
  const _PillAction({required this.label, required this.icon, required this.onTap});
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
          height: 40,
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

/// The water counter: a glass filling behind the litre figure, the glasses
/// left, and the two buttons that move it. It is the tallest block on the page
/// because water is the thing he taps most often.
class _WaterBlock extends ConsumerStatefulWidget {
  const _WaterBlock({required this.water, required this.goal, required this.isArabic});
  final int water;
  final int goal;
  final bool isArabic;

  @override
  ConsumerState<_WaterBlock> createState() => _WaterBlockState();
}

class _WaterBlockState extends ConsumerState<_WaterBlock> with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(vsync: this, duration: const Duration(seconds: 5))..repeat();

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
    const water = Color(0xFF4FA8DC);
    final glasses = widget.water;
    final goal = widget.goal;
    final goalLitres = (goal * 250) / 1000;
    final isArabic = widget.isArabic;

    // The level travels to the new count instead of jumping: the same liquid
    // move the v46 card had, for a glass added and for a glass taken back.
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: glasses.toDouble()),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) {
        final ratio = goal <= 0 ? 0.0 : (animated / goal).clamp(0.0, 1.0);
        final litres = (animated * 250) / 1000;
        return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.card),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark ? const [Color(0xFF12161B), Color(0xFF0A0D11)] : const [Color(0xFFFFFFFF), Color(0xFFEAF3F9)],
          ),
          border: Border.all(color: water.withValues(alpha: 0.28)),
          borderRadius: BorderRadius.circular(Radii.card),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _wave,
                builder: (context, _) => CustomPaint(
                  painter: _WavePainter(level: ratio, phase: _wave.value, color: water, dark: isDark),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Insets.l),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.droplet, size: 18, color: water),
                      const SizedBox(width: 8),
                      MicroLabel(widget.isArabic ? 'المية' : 'Water', color: isDark ? water : const Color(0xFF1E6E9C)),
                      const Spacer(),
                      MicroLabel(
                        widget.isArabic ? '${numText(glasses)} من ${numText(goal)} كوب' : '$glasses of $goal glasses',
                        color: isDark ? Brand.cream.withValues(alpha: 0.7) : const Color(0xFF40606F),
                      ),
                    ],
                  ),
                  const SizedBox(height: Insets.m),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        litres.toStringAsFixed(2),
                        style: text.displayMedium?.copyWith(
                          fontSize: 44,
                          height: 1,
                          color: isDark ? Brand.cream : const Color(0xFF10394F),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          widget.isArabic ? 'لتر' : 'L',
                          style: text.titleSmall?.copyWith(color: isDark ? Brand.cream.withValues(alpha: 0.7) : const Color(0xFF40606F)),
                        ),
                      ),
                      const Spacer(),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          MicroLabel(
                            widget.isArabic ? 'من ${goalLitres.toStringAsFixed(2)} لتر' : 'of ${goalLitres.toStringAsFixed(2)} L',
                            color: isDark ? Brand.cream.withValues(alpha: 0.62) : const Color(0xFF5A7C8B),
                          ),
                          const SizedBox(height: 2),
                          MicroLabel(
                            widget.isArabic ? 'فاضل ${numText((goal - glasses).clamp(0, 99))} كوب' : '${(goal - glasses).clamp(0, 99)} left',
                            color: isDark ? Brand.cream.withValues(alpha: 0.62) : const Color(0xFF5A7C8B),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      _GlassButton(
                        icon: LucideIcons.minus,
                        tone: water,
                        semanticLabel: widget.isArabic ? 'شيل كوب' : 'Remove a glass',
                        onTap: glasses > 0 ? () => ref.read(waterProvider.notifier).removeGlass() : null,
                      ),
                      const SizedBox(width: Insets.s),
                      _GlassButton(
                        icon: LucideIcons.plus,
                        tone: water,
                        semanticLabel: widget.isArabic ? 'أضف كوب' : 'Add a glass',
                        onTap: () => ref.read(waterProvider.notifier).addGlass(),
                      ),
                      const Spacer(),
                      MicroLabel(
                        widget.isArabic ? 'الكوب ٢٥٠ مل' : '250 ml a glass',
                        color: isDark ? Brand.cream.withValues(alpha: 0.5) : const Color(0xFF5A7C8B),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
        );
      },
    );
  }
}

/// A slow wave at the water's surface, filling the card from the bottom.
class _WavePainter extends CustomPainter {
  _WavePainter({required this.level, required this.phase, required this.color, required this.dark});
  final double level;
  final double phase;
  final Color color;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (level <= 0) return;
    final top = size.height * (1 - level);
    // Two offset sine waves: the surface reads as water rather than a straight
    // line, and the second one moves against the first.
    for (int i = 0; i < 2; i++) {
      final shift = i == 0 ? 0.0 : 0.55;
      final amplitude = i == 0 ? 4.0 : 3.0;
      final path = Path()..moveTo(0, top);
      for (double x = 0; x <= size.width; x += 4) {
        final y = top + math.sin((x / size.width * 2 * math.pi) + (phase + shift) * 2 * math.pi) * amplitude;
        path.lineTo(x, y);
      }
      path
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(
        path,
        Paint()..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: (dark ? 0.30 : 0.26) * (i == 0 ? 1.0 : 0.6)),
            color.withValues(alpha: (dark ? 0.14 : 0.10) * (i == 0 ? 1.0 : 0.6)),
          ],
        ).createShader(Rect.fromLTWH(0, top, size.width, size.height - top)),
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.level != level || old.phase != phase || old.dark != dark;
}

/// A 44 px round tap target, so the counter works with a thumb.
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
              color: tone.withValues(alpha: enabled ? 0.16 : 0.06),
              border: Border.all(color: tone.withValues(alpha: enabled ? 0.40 : 0.15)),
            ),
            child: Icon(icon, size: 22, color: enabled ? tone : scheme.onSurfaceVariant.withValues(alpha: 0.4)),
          ),
        ),
      ),
    );
  }
}
