import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/dao/program_dao.dart';
import '../../core/format/ar_num.dart';
import '../../core/motion_flag.dart';
import '../../core/plan/injury_safety.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/motion.dart';
import '../sessions/session_screen.dart';
import '../exercises/exercise_detail_screen.dart';
import '../exercises/repdb.dart';

/// One program: its cover, what it is for, and every day with its exercises.
/// The list carries a search field and muscle chips, and each row slides in
/// with its thumbnail, name, muscle tag and equipment tag.
class ProgramDetailScreen extends ConsumerStatefulWidget {
  const ProgramDetailScreen({super.key, required this.program});

  final Program program;

  @override
  ConsumerState<ProgramDetailScreen> createState() => _ProgramDetailScreenState();
}

class _ProgramDetailScreenState extends ConsumerState<ProgramDetailScreen> {
  final TextEditingController _search = TextEditingController();
  String? _group;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _start(ProgramDay day) async {
    final dao = ref.read(sessionDaoProvider);
    final id = await dao.startSession(
      name: '${widget.program.nameAr} · ${day.name}',
      exerciseIds: day.exerciseIds,
      programId: widget.program.id,
      programDayId: day.id,
    );
    ref.invalidate(activeSessionProvider);
    ref.invalidate(todayTrainingProvider);
    if (!mounted) return;
    await Navigator.of(context).push(sharedAxisRoute(SessionScreen(sessionId: id)));
    ref.invalidate(todayTrainingProvider);
  }

  bool _matches(ProgramExercise e, String query) {
    if (_group != null && e.group != _group) return false;
    if (query.isEmpty) return true;
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return e.nameAr.toLowerCase().contains(q) ||
        e.nameEn.toLowerCase().contains(q) ||
        e.muscleAr.toLowerCase().contains(q) ||
        e.equipmentAr.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final arabic = ref.watch(settingsProvider).locale == 'ar';
    final answers = ref.watch(onboardingProvider).asData?.value;
    final program = widget.program;
    final note = arabic
        ? injuryNoteAr(answers?.injuries ?? const <String>{})
        : injuryNoteEn(answers?.injuries ?? const <String>{});
    final query = _search.text;
    final days = [
      for (final d in program.days)
        if (d.exercises.any((e) => _matches(e, query))) d,
    ];
    final total = days.fold<int>(0, (sum, d) => sum + d.exercises.where((e) => _matches(e, query)).length);

    return Stack(
      fit: StackFit.expand,
      children: [
        const _SceneBackground(),
        Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(backgroundColor: Colors.transparent),
        body: ListView.builder(
          padding: const EdgeInsets.fromLTRB(Insets.page, Insets.s, Insets.page, 32),
          itemCount: days.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(program.name(arabic), style: text.headlineSmall?.copyWith(color: Colors.white)),
                      if (program.tagline(arabic).isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(program.tagline(arabic),
                            style: text.bodySmall?.copyWith(color: Colors.white70)),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        _partsLine(program, arabic),
                        style: text.labelSmall?.copyWith(color: Colors.white70, letterSpacing: 0),
                      ),
                    ],
                  ),
                  if (note != null) ...[
                    const SizedBox(height: Insets.m),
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
                  const SizedBox(height: Insets.l),
                  _SearchField(controller: _search, arabic: arabic, onChanged: () => setState(() {})),
                  const SizedBox(height: Insets.m),
                  _GroupChips(
                    arabic: arabic,
                    selected: _group,
                    onSelect: (g) => setState(() => _group = g),
                  ),
                  const SizedBox(height: Insets.m),
                  Text(
                    exerciseCount(total, arabic: arabic),
                    style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: 0),
                  ),
                  const SizedBox(height: Insets.s),
                ],
              );
            }
            final d = days[i - 1];
            final visible = [for (final e in d.exercises) if (_matches(e, query)) e];
            return _StaggeredRow(
              key: ValueKey('${d.id}_${_group ?? 'all'}_$query'),
              index: 0,
              child: Padding(
                padding: const EdgeInsets.only(bottom: Insets.m),
                child: Container(
                  padding: const EdgeInsets.all(Insets.l),
                  decoration: BoxDecoration(
                    // Glass over the scene, not a solid card: the gym stays
                    // visible behind the sessions.
                    color: Colors.black.withValues(alpha: 0.34),
                    borderRadius: BorderRadius.circular(Radii.card),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _DayBadge(index: d.index + 1),
                          const SizedBox(width: Insets.m),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(d.label(arabic), style: text.titleMedium),
                                const SizedBox(height: 2),
                                Text(exerciseCount(visible.length, arabic: arabic), style: text.bodySmall),
                              ],
                            ),
                          ),
                          const SizedBox(width: Insets.s),
                          PressScale(child: FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              visualDensity: VisualDensity.compact,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: d.exerciseIds.isEmpty ? null : () => _start(d),
                            child: Text(arabic ? 'ابدأ' : 'Start'),
                          )),
                        ],
                      ),
                      const SizedBox(height: Insets.m),
                      Divider(height: 1, color: scheme.outlineVariant),
                      const SizedBox(height: Insets.xs),
                      for (final (j, e) in visible.indexed)
                        _StaggeredRow(
                          key: ValueKey('${d.id}_${e.exerciseId}_${_group ?? 'all'}_$query'),
                          index: j,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => Navigator.of(context)
                                .push(sharedAxisRoute(ExerciseDetailScreen(exerciseId: e.exerciseId))),
                            child: _ExerciseRow(exercise: e, index: j, arabic: arabic),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
      ],
    );
  }
}

/// One exercise: whole thumbnail, name, muscle tag, equipment tag.
class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({required this.exercise, required this.index, required this.arabic});

  final ProgramExercise exercise;
  final int index;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Insets.s, vertical: 6),
        decoration: BoxDecoration(
          // Its own dark glass: the gym scene stays visible behind the list,
          // and the name still reads over it.
          color: Colors.black.withValues(alpha: 0.42),
          borderRadius: BorderRadius.circular(Radii.field),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: Row(
        children: [
          // Whole art inside its plate: contain, padding, and nothing that
          // clips it — a moving row can never crop the picture.
          Container(
            width: 52,
            height: 52,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              // The art keeps its own card: a dark plate behind the drawing,
              // the picture itself untouched — no tint, no cut-out.
              color: const Color(0xFF17140F),
              borderRadius: BorderRadius.circular(Radii.chip),
              border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
            ),
            child: _AnimatedThumb(path: exercise.mediaPath, muscle: exercise.muscleCode),
          ),
          const SizedBox(width: Insets.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 18,
                      child: Text(
                        numText(index + 1),
                        style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: 0),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        exercise.name(arabic),
                        style: text.bodyMedium?.copyWith(color: scheme.onSurface, height: 1.35),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                // One line of chips, then the prescription under them: the name
                // keeps its full width and the row keeps its old height.
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 18),
                  child: Row(
                    children: [
                      if (exercise.muscle(arabic).isNotEmpty)
                        Flexible(
                          child: _Tag(label: exercise.muscle(arabic), color: const Color(0xFF2FBF8F)),
                        ),
                      if (exercise.equipment(arabic).isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          child: _Tag(label: exercise.equipment(arabic), color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ],
                  ),
                ),
                if (exercise.doseLabel(arabic) != null) ...[
                  const SizedBox(height: 3),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 18),
                    child: Text(
                      exercise.doseLabel(arabic)!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelSmall?.copyWith(color: Colors.white70, letterSpacing: 0, fontSize: 11),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}

/// The exercise's own animated card, three frames, shown whole inside its
/// plate. Only rows that are built (so only rows on screen) run a timer, and
/// the next frame is decoded small so the list keeps its scrolling smooth.
class _AnimatedThumb extends StatefulWidget {
  const _AnimatedThumb({required this.path, this.muscle = ''});
  final String? path;
  final String muscle;

  @override
  State<_AnimatedThumb> createState() => _AnimatedThumbState();
}

class _AnimatedThumbState extends State<_AnimatedThumb> {
  Timer? _timer;
  int _frame = 0;

  List<String> get _frames {
    final base = widget.path;
    if (base == null) return const <String>[];
    if (!base.endsWith('/1.webp')) return [base];
    return [for (var i = 1; i <= 3; i++) base.replaceFirst('/1.webp', '/$i.webp')];
  }

  @override
  void initState() {
    super.initState();
    if (_frames.length > 1) {
      _timer = Timer.periodic(const Duration(milliseconds: 850), (_) {
        if (mounted) setState(() => _frame = (_frame + 1) % _frames.length);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final frames = _frames;
    if (frames.isEmpty) {
      // No drawing for this exercise yet: the muscle map is the honest stand-in.
      return Padding(
        padding: const EdgeInsets.all(2),
        child: MuscleThumb(muscle: widget.muscle, size: 52),
      );
    }
    return Image.asset(
      frames[_frame],
      fit: BoxFit.contain,
      gaplessPlayback: true,
      cacheWidth: 160,
      errorBuilder: (context, _, _) => const Icon(LucideIcons.dumbbell, size: 20, color: Colors.white70),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Text(label, style: text.labelSmall?.copyWith(color: color, letterSpacing: 0, fontSize: 10)),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.arabic, required this.onChanged});
  final TextEditingController controller;
  final bool arabic;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TextField(
      controller: controller,
      onChanged: (_) => onChanged(),
      textInputAction: TextInputAction.search,
      style: Theme.of(context).textTheme.bodyMedium,
      decoration: InputDecoration(
        hintText: arabic ? 'ابحث في التمارين' : 'Search exercises',
        prefixIcon: Icon(LucideIcons.search, size: 18, color: scheme.onSurfaceVariant),
        filled: true,
        fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        contentPadding: const EdgeInsets.symmetric(horizontal: Insets.m, vertical: Insets.m),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.field),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.field),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
      ),
    );
  }
}

class _GroupChips extends StatelessWidget {
  const _GroupChips({required this.arabic, required this.selected, required this.onSelect});
  final bool arabic;
  final String? selected;
  final void Function(String?) onSelect;

  static const _groups = <String?, String>{
    null: 'الكل',
    'chest': 'صدر',
    'back': 'ظهر',
    'shoulders': 'أكتاف',
    'legs': 'أرجل',
  };

  static const _groupsEn = <String?, String>{
    null: 'All',
    'chest': 'Chest',
    'back': 'Back',
    'shoulders': 'Shoulders',
    'legs': 'Legs',
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final labels = arabic ? _groups : _groupsEn;
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final entry in labels.entries)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                label: Text(entry.value),
                selected: selected == entry.key,
                onSelected: (_) => onSelect(entry.key),
                showCheckmark: false,
                labelStyle: text.labelMedium?.copyWith(
                  color: selected == entry.key ? scheme.onPrimary : scheme.onSurfaceVariant,
                  letterSpacing: 0,
                ),
                backgroundColor: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                selectedColor: scheme.primary,
                side: BorderSide(color: scheme.outlineVariant),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.pill)),
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
            ),
        ],
      ),
    );
  }
}

/// Fade and a short slide, staggered by position, so a list settles in
/// instead of appearing all at once.
class _StaggeredRow extends StatefulWidget {
  const _StaggeredRow({super.key, required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  State<_StaggeredRow> createState() => _StaggeredRowState();
}

class _StaggeredRowState extends State<_StaggeredRow> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );

  Timer? _start;

  @override
  void initState() {
    super.initState();
    final delay = Duration(milliseconds: (widget.index.clamp(0, 12)) * 45);
    _start = Timer(delay, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _start?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return AnimatedBuilder(
      animation: curved,
      builder: (context, child) => Opacity(
        opacity: curved.value.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, 10 * (1 - curved.value)), child: child),
      ),
      child: widget.child,
    );
  }
}


/// The page background: one dark gym scene — red rim light, haze, a loaded
/// barbell — pushing in and drifting, then reversing on the same path, so the
/// loop has no jump. Paused when the app is backgrounded, still under reduced
/// motion.
class _SceneBackground extends StatefulWidget {
  const _SceneBackground();

  static const String scene = 'assets/bg/program_scene.jpg';

  @override
  State<_SceneBackground> createState() => _SceneBackgroundState();
}

class _SceneBackgroundState extends State<_SceneBackground>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _drift =
      AnimationController(vsync: this, duration: const Duration(seconds: 24))..repeat(reverse: true);
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MotionFlag.freeze || (MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    if (reduce) {
      _drift.stop();
    } else if (_visible && !_drift.isAnimating) {
      _drift.repeat(reverse: true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed;
    if (visible == _visible) return;
    _visible = visible;
    if (visible && !MotionFlag.freeze) {
      _drift.repeat(reverse: true);
    } else {
      _drift.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: _drift,
            builder: (context, child) {
              final t = Curves.easeInOut.transform(_drift.value);
              return Transform.scale(
                // Slight overscan so the softened edges never show.
                scale: 1.04 + 0.12 * t,
                child: Transform.translate(offset: Offset(-12 + 24 * t, 8 - 16 * t), child: child),
              );
            },
            // A light blur on the scene only: the gym stays recognisable
            // (neon, rack, barbell) but the type over it reads cleanly. The
            // glass rows and the text sit above this layer and stay sharp.
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 3, sigmaY: 3, tileMode: TileMode.clamp),
              child: Image.asset(
                _SceneBackground.scene,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                cacheWidth: 1200,
              ),
            ),
          ),
          // Light enough that the neon and the barbell read through it.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.10),
                  Colors.black.withValues(alpha: 0.26),
                  Colors.black.withValues(alpha: 0.44),
                ],
                stops: const [0, 0.45, 1],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayBadge extends StatelessWidget {
  const _DayBadge({required this.index});
  final int index;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(Radii.field),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.28)),
      ),
      child: Text(
        numText(index),
        style: text.titleMedium?.copyWith(color: scheme.primary, height: 1),
      ),
    );
  }
}

/// The count line under a program name. The tagline often already carries the
/// length ("٤ أيام، قوة بالأرقام"), so the line only repeats it when the tagline
/// does not, and always carries the exercise count.
String _partsLine(Program program, bool arabic) {
  final days = program.daysCount;
  final exercises = program.days.fold<int>(0, (a, d) => a + d.exercises.length);
  final tagline = program.tagline(arabic);
  final taglineHasDays = tagline.contains('يوم') ||
      tagline.contains('أيام') ||
      tagline.toLowerCase().contains('day');
  final daysText = arabic
      ? (days == 2 ? 'يومان' : '${arDigits('$days')} أيام')
      : '$days days';
  final exText = arabic ? '${arDigits('$exercises')} تمارين' : '$exercises exercises';
  if (exercises == 0) return taglineHasDays ? '' : daysText;
  return taglineHasDays ? exText : '$daysText · $exText';
}
