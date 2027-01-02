import 'package:animations/animations.dart';
import 'package:shimmer/shimmer.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/motion_flag.dart';
import '../../core/format/ar_num.dart';

/// Central motion policy for FitEG.
///
/// * Every animation is capped at 300 ms.
/// * Everything stops when the platform asks for reduced motion
///   (`MediaQuery.disableAnimations`, i.e. "Remove animations" / "Reduce motion").
/// * Long lists animate only their first [listMotionLimit] rows.
const Duration kMotionFast = Duration(milliseconds: 180);
const Duration kMotionNormal = Duration(milliseconds: 260);
const Duration kMotionMax = Duration(milliseconds: 300);
const int listMotionLimit = 10;

bool reduceMotion(BuildContext context) =>
    MotionFlag.freeze || (MediaQuery.maybeOf(context)?.disableAnimations ?? false);

/// Whether a list row at [index] is allowed to animate.
bool animatesRow(BuildContext context, int index) => !reduceMotion(context) && index < listMotionLimit;

/// Shared-axis page transition (horizontal for forward navigation).
Route<T> sharedAxisRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: reduceMotionForRoute ? kMotionFast : kMotionMax,
      reverseTransitionDuration: kMotionFast,
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, animation, secondary, child) => SharedAxisTransition(
        animation: animation,
        secondaryAnimation: secondary,
        transitionType: SharedAxisTransitionType.horizontal,
        fillColor: Colors.transparent,
        child: child,
      ),
    );

/// Fade-through transition for switches between sibling screens (tabs, swaps).
Route<T> fadeThroughRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: reduceMotionForRoute ? kMotionFast : kMotionMax,
      reverseTransitionDuration: kMotionFast,
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, animation, secondary, child) => FadeThroughTransition(
        animation: animation,
        secondaryAnimation: secondary,
        fillColor: Colors.transparent,
        child: child,
      ),
    );

/// Set by the app shell when the platform asks for reduced motion, so routes
/// created outside a build context can still honour it.
bool reduceMotionForRoute = false;

/// Shimmer skeleton used instead of a bare spinner while data loads.
class SkeletonList extends StatefulWidget {
  const SkeletonList({super.key, this.rows = 6, this.height = 76});
  final int rows;
  final double height;

  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _controller.stop();
      _controller.value = 0.35;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.onSurface.withValues(alpha: 0.06);
    final highlight = scheme.onSurface.withValues(alpha: 0.13);
    return Shimmer.fromColors(
      baseColor: base,
      highlightColor: highlight,
      enabled: !reduceMotion(context),
      period: const Duration(milliseconds: 1100),
      child: ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          itemCount: widget.rows,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) => Container(
            height: widget.height,
            decoration: BoxDecoration(color: base, borderRadius: BorderRadius.circular(18)),
          ),
        ),
    );
  }
}

/// A filled button that reacts to touch: it dips while pressed, carries a warm
/// glow that drifts, and swaps its label for a spinner while [loading].
class GlowButton extends StatefulWidget {
  const GlowButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? icon;
  final bool loading;
  final bool expand;

  @override
  State<GlowButton> createState() => _GlowButtonState();
}

class _GlowButtonState extends State<GlowButton> with SingleTickerProviderStateMixin {
  late final AnimationController _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  bool _down = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _glow.stop();
      _glow.value = 0.35;
    } else if (!_glow.isAnimating) {
      _glow.repeat();
    }
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = widget.onPressed != null && !widget.loading;
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: enabled
          ? (_) {
              setState(() => _down = false);
              widget.onPressed!.call();
            }
          : null,
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: kMotionFast,
        curve: Curves.easeOutCubic,
        child: AnimatedBuilder(
          animation: _glow,
          builder: (context, child) {
            final drift = 0.5 + 0.5 * (1 - (2 * (_glow.value - 0.5)).abs());
            return Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.18 + 0.14 * drift),
                    blurRadius: 18 + 12 * drift,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: child,
            );
          },
          child: Container(
            width: widget.expand ? double.infinity : null,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0xFFFFC773), Color(0xFFF0812E)],
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
            // The label is scaled down to the room it has, never cut with an
            // ellipsis: a button that says "ابدأ التمر..." is a button whose
            // words he cannot read.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.loading)
                    const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black87))
                  else if (widget.icon != null) ...[
                    widget.icon!,
                    const SizedBox(width: 8),
                  ],
                  if (!widget.loading)
                    Text(
                      widget.label,
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(color: Color(0xFF1A1208), fontWeight: FontWeight.w600, fontSize: 15, letterSpacing: 0),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Counts a number up from zero when it first appears, and re-runs when the
/// value changes. Jumps straight to the value when motion is reduced.
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    this.style,
    this.decimals = 0,
    this.suffix = '',
  });

  final double value;
  final TextStyle? style;
  final int decimals;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotion(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduce ? value : 0, end: value),
      duration: reduce ? Duration.zero : const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text('${numText(v, decimals: decimals)}$suffix', style: style),
    );
  }
}

/// Wraps any tappable so it dips slightly under the finger. It listens to
/// pointer events instead of taking the gesture, so the child keeps its own
/// onPressed, ripple and semantics.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.scale = 0.96});

  final Widget child;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotion(context);
    return Listener(
      onPointerDown: (_) => setState(() => _down = true),
      onPointerUp: (_) => setState(() => _down = false),
      onPointerCancel: (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down && !reduce ? widget.scale : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
