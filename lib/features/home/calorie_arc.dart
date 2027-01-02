import 'dart:math' as math;
import 'dart:ui' show BlurStyle, MaskFilter;

import 'package:material_ui/material_ui.dart';

import '../../core/motion_flag.dart';
import '../../core/theme/tokens.dart';

/// The calorie arc, and the sparks that fly off it.
///
/// The arc runs 250 degrees and its filled part goes orange, yellow, green as
/// the day fills. Everything is painted on a canvas: the tip is
/// `(cx + r cos t, cy + r sin t)`, and the sparks are born at that point and
/// travel along the arc's tangent, so they always sit exactly on the tip, at
/// any value, at any size.
///
/// The burst fires when [value] changes - a meal is logged - and settles. With
/// motion off it is not animated at all; [previewBurst] paints one still frame
/// of a burst so a screenshot can show what the moment looks like.
class CalorieArc extends StatefulWidget {
  const CalorieArc({
    super.key,
    required this.value,
    required this.target,
    required this.child,
    this.size = 196,
    this.thickness = 14,
    this.previewBurst = false,
    this.colors = const [Color(0xFFF0812E), Color(0xFFFFC93C), Color(0xFF3ED37F)],
  });

  final double value;
  final double target;
  final Widget child;
  final double size;
  final double thickness;
  final bool previewBurst;
  final List<Color> colors;

  /// The still frame a capture paints: early in the burst, when the sparks are
  /// still close to the tip and bright.
  static const double previewBurstAt = 0.22;

  @override
  State<CalorieArc> createState() => _CalorieArcState();
}

class _CalorieArcState extends State<CalorieArc> with SingleTickerProviderStateMixin {
  late final AnimationController _burst = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didUpdateWidget(CalorieArc oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && widget.value > oldWidget.value) {
      if (!MotionFlag.freeze) _burst.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ratio = widget.target <= 0 ? 0.0 : (widget.value / widget.target).clamp(0.0, 1.0);
    final still = MotionFlag.freeze && widget.previewBurst;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (still)
            Positioned.fill(
              child: CustomPaint(
                painter: _ArcPainter(
                  ratio: ratio,
                  thickness: widget.thickness,
                  colors: widget.colors,
                  track: scheme.brightness == Brightness.dark
                      ? Brand.cream.withValues(alpha: 0.10)
                      : scheme.onSurface.withValues(alpha: 0.08),
                  burst: CalorieArc.previewBurstAt,
                ),
              ),
            )
          else
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _burst,
                builder: (context, _) => CustomPaint(
                  painter: _ArcPainter(
                    ratio: ratio,
                    thickness: widget.thickness,
                    colors: widget.colors,
                    track: scheme.brightness == Brightness.dark
                        ? Brand.cream.withValues(alpha: 0.10)
                        : scheme.onSurface.withValues(alpha: 0.08),
                    burst: _burst.isAnimating ? _burst.value : -1,
                  ),
                ),
              ),
            ),
          Padding(padding: EdgeInsets.all(widget.thickness + 10), child: widget.child),
        ],
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter({required this.ratio, required this.thickness, required this.colors, required this.track, required this.burst});

  final double ratio;
  final double thickness;
  final List<Color> colors;
  final Color track;
  final double burst;

  /// The arc starts at the lower left and runs clockwise, leaving the gap at
  /// the bottom of the card.
  static const double startAngle = 145 * math.pi / 180;
  static const double sweep = 250 * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - thickness) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // The empty part of the ring.
    canvas.drawArc(
      rect,
      startAngle,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness
        ..strokeCap = StrokeCap.round
        ..color = track,
    );

    if (ratio <= 0) return;
    final filled = sweep * ratio;
    final gradient = SweepGradient(
      startAngle: startAngle,
      endAngle: startAngle + sweep,
      colors: colors,
      stops: const [0.0, 0.55, 1.0],
    ).createShader(rect);

    // A soft glow under the ring, then the ring itself in the gradient.
    canvas.drawArc(
      rect,
      startAngle,
      filled,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness * 1.6
        ..strokeCap = StrokeCap.round
        ..color = _tipColor.withValues(alpha: 0.30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawArc(
      rect,
      startAngle,
      filled,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness
        ..strokeCap = StrokeCap.round
        ..shader = gradient,
    );

    // The tip: a bright dot with its own halo.
    final tip = _tipOffset(center, radius);
    canvas.drawCircle(tip, thickness * 0.75, Paint()..color = _tipColor.withValues(alpha: 0.35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    canvas.drawCircle(tip, thickness * 0.40, Paint()..color = Colors.white.withValues(alpha: 0.92));
    canvas.drawCircle(tip, thickness * 0.24, Paint()..color = _tipColor);

    if (burst >= 0) {
      paintSparks(
        canvas,
        origin: tip,
        direction: startAngle + filled + math.pi / 2,
        progress: burst,
        color: _tipColor,
        seed: 7,
      );
    }
  }

  Offset _tipOffset(Offset center, double radius) {
    final angle = startAngle + sweep * ratio;
    return Offset(center.dx + radius * math.cos(angle), center.dy + radius * math.sin(angle));
  }

  Color get _tipColor {
    if (colors.length < 2) return colors.first;
    final t = (ratio * (colors.length - 1)).clamp(0.0, colors.length - 1.0);
    final i = t.floor().clamp(0, colors.length - 2);
    return Color.lerp(colors[i], colors[i + 1], t - i)!;
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.ratio != ratio || old.burst != burst || old.track != track;
}

/// A macro bar with the same burst at its tip: the bar fills to the value and
/// the sparks come off the end of the fill, not the end of the track.
class SparkBar extends StatefulWidget {
  const SparkBar({
    super.key,
    required this.label,
    required this.value,
    required this.target,
    required this.color,
    required this.unit,
    required this.caption,
    this.previewBurst = false,
  });

  final String label;
  final double value;
  final double target;
  final Color color;
  final String unit;
  final String caption;
  final bool previewBurst;

  @override
  State<SparkBar> createState() => _SparkBarState();
}

class _SparkBarState extends State<SparkBar> with SingleTickerProviderStateMixin {
  late final AnimationController _burst = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didUpdateWidget(SparkBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && widget.value > oldWidget.value && !MotionFlag.freeze) {
      _burst.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ratio = widget.target <= 0 ? 0.0 : (widget.value / widget.target).clamp(0.0, 1.0);
    final still = MotionFlag.freeze && widget.previewBurst;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(width: 7, height: 7, decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Text(widget.label, style: text.titleSmall?.copyWith(color: Brand.cream.withValues(alpha: 0.9))),
            const Spacer(),
            Text(widget.caption, style: text.labelSmall?.copyWith(color: Brand.cream.withValues(alpha: 0.62))),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 18,
          child: still
              ? CustomPaint(
                  painter: _BarPainter(ratio: ratio, color: widget.color, burst: CalorieArc.previewBurstAt),
                  child: const SizedBox.expand(),
                )
              : AnimatedBuilder(
                  animation: _burst,
                  builder: (context, _) => CustomPaint(
                    painter: _BarPainter(ratio: ratio, color: widget.color, burst: _burst.isAnimating ? _burst.value : -1),
                    child: const SizedBox.expand(),
                  ),
                ),
        ),
      ],
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({required this.ratio, required this.color, required this.burst});
  final double ratio;
  final Color color;
  final double burst;

  @override
  void paint(Canvas canvas, Size size) {
    const barHeight = 6.0;
    final y = (size.height - barHeight) / 2;
    final track = RRect.fromRectAndRadius(Rect.fromLTWH(0, y, size.width, barHeight), const Radius.circular(3));
    canvas.drawRRect(track, Paint()..color = Brand.cream.withValues(alpha: 0.12));

    if (ratio <= 0) return;
    final w = size.width * ratio;
    final fill = RRect.fromRectAndRadius(Rect.fromLTWH(0, y, w, barHeight), const Radius.circular(3));
    canvas.drawRRect(
      fill.inflate(2),
      Paint()..color = color.withValues(alpha: 0.35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawRRect(fill, Paint()..color = color);

    // The tip of the fill, with a bright cap and the sparks off it.
    final tip = Offset(w, size.height / 2);
    canvas.drawCircle(tip, 4.5, Paint()..color = color.withValues(alpha: 0.4)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    canvas.drawCircle(tip, 2.2, Paint()..color = Colors.white.withValues(alpha: 0.9));

    if (burst >= 0) {
      paintSparks(canvas, origin: tip, direction: -math.pi / 2, progress: burst, color: color, seed: 11);
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.ratio != ratio || old.burst != burst || old.color != color;
}

/// The sparks themselves: a short-lived spray from [origin], thrown around
/// [direction], thinning and shrinking as [progress] runs 0 to 1.
///
/// The field is seeded, so the same moment always paints the same sparks: a
/// screenshot of the burst is the burst, not a random frame.
void paintSparks(
  Canvas canvas, {
  required Offset origin,
  required double direction,
  required double progress,
  required Color color,
  required int seed,
}) {
  final random = math.Random(seed);
  const count = 26;
  for (int i = 0; i < count; i++) {
    final spread = (random.nextDouble() - 0.5) * 1.9;
    final angle = direction + spread;
    final speed = 14 + random.nextDouble() * 46;
    final size = 0.9 + random.nextDouble() * 1.9;
    final lag = random.nextDouble() * 0.18;
    final t = ((progress - lag) / (1 - lag)).clamp(0.0, 1.0);
    if (t <= 0) continue;
    final distance = speed * t;
    final pos = Offset(origin.dx + math.cos(angle) * distance, origin.dy + math.sin(angle) * distance + 10 * t * t);
    final fade = math.pow(1 - t, 1.6).toDouble();
    final tint = i.isEven ? Color.lerp(color, Colors.white, 0.55)! : color;
    canvas.drawCircle(pos, size * (0.6 + fade * 0.8), Paint()..color = tint.withValues(alpha: fade * 0.95));
    if (i % 5 == 0) {
      // A few long streaks, so the burst reads as movement rather than dots.
      final tail = Offset(origin.dx + math.cos(angle) * distance * 0.7, origin.dy + math.sin(angle) * distance * 0.7 + 10 * t * t * 0.5);
      canvas.drawLine(
        tail,
        pos,
        Paint()
          ..color = tint.withValues(alpha: fade * 0.5)
          ..strokeWidth = size * 0.9
          ..strokeCap = StrokeCap.round,
      );
    }
  }
}
