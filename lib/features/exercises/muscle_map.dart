import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import 'body_paths.dart';

/// Data codes the drawing has no separate shape for, folded onto the nearest
/// shape it does have. The highlight is still anatomically right: the lats are
/// drawn as part of the upper-back block, the side delt as part of the shoulder.
const Map<String, String> kMuscleAliases = {
  'lats': 'upper_back',
  'shoulders_side': 'shoulders_front',
  'adductors': 'abductors',
};

/// Targets that are not muscles at all: a body map would say nothing about them.
const Set<String> kNonMuscleTargets = {'cardio', 'mobility'};

bool isMuscleTarget(String code) => !kNonMuscleTargets.contains(code);

/// The muscles an exercise trains, on a real anatomy outline.
///
/// The two figures come from react-body-highlighter (MIT): its SVG polygon
/// points, one set per muscle group, painted straight onto the canvas so the
/// highlight sits exactly on the muscle instead of an approximation.
class MiniMuscleMap extends StatelessWidget {
  const MiniMuscleMap({
    super.key,
    required this.primary,
    this.secondary = const [],
    this.height = 220,
    this.primaryColor = Brand.amber,
    this.secondaryColor = Brand.sage,
  });

  final String primary;
  final List<String> secondary;
  final double height;
  final Color primaryColor;
  final Color secondaryColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final labelStyle = text.labelSmall?.copyWith(letterSpacing: 0, color: scheme.onSurfaceVariant);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Expanded(child: _Figure(paths: kAnteriorMuscles, primary: primary, secondary: secondary, primaryColor: primaryColor, secondaryColor: secondaryColor, outline: scheme.onSurface.withValues(alpha: scheme.brightness == Brightness.dark ? 0.75 : 0.82), base: scheme.onSurface.withValues(alpha: scheme.brightness == Brightness.dark ? 0.30 : 0.32))),
                    Text('أمامي', style: labelStyle),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  children: [
                    Expanded(child: _Figure(paths: kPosteriorMuscles, primary: primary, secondary: secondary, primaryColor: primaryColor, secondaryColor: secondaryColor, outline: scheme.onSurface.withValues(alpha: scheme.brightness == Brightness.dark ? 0.75 : 0.82), base: scheme.onSurface.withValues(alpha: scheme.brightness == Brightness.dark ? 0.30 : 0.32))),
                    Text('خلفي', style: labelStyle),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Dot(color: primaryColor),
            const SizedBox(width: 5),
            Text('العضلة الأساسية', style: labelStyle),
            const SizedBox(width: 14),
            _Dot(color: secondaryColor),
            const SizedBox(width: 5),
            Text('مساعدة', style: labelStyle),
          ],
        ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}

/// The drawing bounds of one figure. Each figure is scaled by its own bounds,
/// so the pair is drawn at exactly the same height instead of each keeping its
/// own proportions inside a shared box.
class _Bounds {
  _Bounds(this.minX, this.minY, this.maxX, this.maxY);
  final double minX, minY, maxX, maxY;
  double get w => math.max(maxX - minX, 0.001);
  double get h => math.max(maxY - minY, 0.001);
}

final Map<Map<String, List<List<Offset>>>, _Bounds> _boundsCache = {};

_Bounds _boundsOf(Map<String, List<List<Offset>>> paths) {
  final cached = _boundsCache[paths];
  if (cached != null) return cached;
  var minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
  for (final polygons in paths.values) {
    for (final points in polygons) {
      for (final p in points) {
        minX = math.min(minX, p.dx);
        minY = math.min(minY, p.dy);
        maxX = math.max(maxX, p.dx);
        maxY = math.max(maxY, p.dy);
      }
    }
  }
  final b = _Bounds(minX, minY, maxX, maxY);
  _boundsCache[paths] = b;
  return b;
}

/// Maps the source's view-box points onto the canvas box, centred.
class _Frame {
  const _Frame(this.scale, this.dx, this.dy);
  final double scale, dx, dy;
  Offset toCanvas(Offset p) => Offset(dx + p.dx * scale, dy + p.dy * scale);
  Offset toView(Offset p) => Offset((p.dx - dx) / scale, (p.dy - dy) / scale);
}

_Frame _frameFor(Map<String, List<List<Offset>>> paths, Size size) {
  final b = _boundsOf(paths);
  final scale = math.min(size.width / b.w, size.height / b.h);
  return _Frame(
    scale,
    (size.width - b.w * scale) / 2 - b.minX * scale,
    (size.height - b.h * scale) / 2 - b.minY * scale,
  );
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.paths,
    required this.primary,
    required this.secondary,
    required this.outline,
    required this.base,
    this.primaryColor = Brand.amber,
    this.secondaryColor = Brand.sage,
  });
  final Map<String, List<List<Offset>>> paths;
  final String primary;
  final List<String> secondary;
  final Color outline;
  final Color base;
  final Color primaryColor;
  final Color secondaryColor;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.infinite,
        painter: _BodyPainter(
          paths: paths,
          primary: primary,
          secondary: secondary,
          outline: outline,
          base: base,
          primaryColor: primaryColor,
          secondaryColor: secondaryColor,
        ),
      );
}

class _BodyPainter extends CustomPainter {
  _BodyPainter({
    required this.paths,
    required this.primary,
    required this.secondary,
    required this.outline,
    required this.base,
    this.highlight = 1,
    this.primaryColor = Brand.amber,
    this.secondaryColor = Brand.sage,
  });
  final Map<String, List<List<Offset>>> paths;
  final String primary;
  final List<String> secondary;
  final Color outline;
  final Color base;
  final double highlight;
  final Color primaryColor;
  final Color secondaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = _frameFor(paths, size);
    final primaryKey = kMuscleAliases[primary] ?? primary;
    final secondaryKeys = {for (final c in secondary) kMuscleAliases[c] ?? c};

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = outline;

    final selectedStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = primaryColor;

    paths.forEach((code, polygons) {
      final fill = Paint()..style = PaintingStyle.fill;
      if (code == primaryKey) {
        fill.color = primaryColor.withValues(alpha: 0.55 + 0.45 * highlight);
      } else if (secondaryKeys.contains(code)) {
        fill.color = secondaryColor.withValues(alpha: 0.9 * highlight);
      } else {
        fill.color = base;
      }
      for (final points in polygons) {
        if (points.isEmpty) continue;
        final path = Path()..moveTo(frame.toCanvas(points.first).dx, frame.toCanvas(points.first).dy);
        for (final p in points.skip(1)) {
          final c = frame.toCanvas(p);
          path.lineTo(c.dx, c.dy);
        }
        path.close();
        canvas.drawPath(path, fill);
        canvas.drawPath(path, stroke);
        if (code == primaryKey) canvas.drawPath(path, selectedStroke);
      }
    });
  }

  @override
  bool shouldRepaint(_BodyPainter old) =>
      old.primary != primary || old.secondary != secondary || old.paths != paths || old.highlight != highlight;
}

/// The muscle under a tap, in the same coordinate space the painter uses.
///
/// Thin segments (forearm, shin, inner thigh) are only a few units wide, so a
/// tap that misses the exact polygon is retried against a slightly inflated
/// copy of each one before it is called a miss.
String? muscleAt(Map<String, List<List<Offset>>> paths, Offset local, Size size) {
  final frame = _frameFor(paths, size);
  final p = frame.toView(local);
  for (final entry in paths.entries) {
    if (entry.key.startsWith('_')) continue;
    for (final polygon in entry.value) {
      if (_pointInside(polygon, p)) return entry.key;
    }
  }
  // Nothing under the finger: take the nearest outline within a comfortable
  // radius. Thin slivers (forearm, shin, delts) are only a few units wide, so
  // the shape itself can never be a 48dp target.
  const reach = 14.0; // view-box units, roughly 24dp at the drawn scale
  String? nearest;
  var best = reach;
  for (final entry in paths.entries) {
    if (entry.key.startsWith('_')) continue;
    for (final polygon in entry.value) {
      final d = _distanceToPolygon(polygon, p);
      if (d < best) {
        best = d;
        nearest = entry.key;
      }
    }
  }
  return nearest;
}

double _distanceToPolygon(List<Offset> polygon, Offset p) {
  var best = double.infinity;
  for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    final d = _distanceToSegment(p, polygon[j], polygon[i]);
    if (d < best) best = d;
  }
  return best;
}

double _distanceToSegment(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
  if (len2 == 0) return (p - a).distance;
  final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / len2).clamp(0.0, 1.0);
  return (p - (a + ab * t)).distance;
}

bool _pointInside(List<Offset> polygon, Offset p) {
  var inside = false;
  for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    final a = polygon[i];
    final b = polygon[j];
    if ((a.dy > p.dy) != (b.dy > p.dy) && p.dx < (b.dx - a.dx) * (p.dy - a.dy) / (b.dy - a.dy) + a.dx) {
      inside = !inside;
    }
  }
  return inside;
}

/// The same body, but each muscle answers a tap.
class InteractiveMuscleMap extends StatelessWidget {
  const InteractiveMuscleMap({super.key, required this.selected, required this.onSelect, this.height = 300});

  final String? selected;
  final ValueChanged<String?> onSelect;
  final double height;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final labelStyle = text.labelSmall?.copyWith(letterSpacing: 0, color: Theme.of(context).colorScheme.onSurfaceVariant);
    return SizedBox(
      height: height,
      child: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                Expanded(child: _TapFigure(paths: kAnteriorMuscles, selected: selected, onSelect: onSelect)),
                Text('أمامي', style: labelStyle),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              children: [
                Expanded(child: _TapFigure(paths: kPosteriorMuscles, selected: selected, onSelect: onSelect)),
                Text('خلفي', style: labelStyle),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TapFigure extends StatelessWidget {
  const _TapFigure({required this.paths, required this.selected, required this.onSelect});

  final Map<String, List<List<Offset>>> paths;
  final String? selected;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return LayoutBuilder(builder: (context, constraints) {
      final size = Size(constraints.maxWidth, constraints.maxHeight);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (details) {
          final hit = muscleAt(paths, details.localPosition, size);
          if (hit == null) return;
          onSelect(hit == selected ? null : hit);
        },
        child: TweenAnimationBuilder<double>(
          key: ValueKey('${identityHashCode(paths)}-$selected'),
          tween: Tween(begin: reduce ? 1 : 0, end: 1),
          duration: reduce ? Duration.zero : Motion.fast,
          curve: Motion.curve,
          builder: (context, t, _) => CustomPaint(
            size: Size.infinite,
            painter: _BodyPainter(
              paths: paths,
              primary: selected ?? '',
              secondary: const [],
              outline: scheme.onSurface.withValues(alpha: scheme.brightness == Brightness.dark ? 0.75 : 0.82),
              base: scheme.onSurface.withValues(alpha: scheme.brightness == Brightness.dark ? 0.30 : 0.32),
              highlight: t,
            ),
          ),
        ),
      );
    });
  }
}
