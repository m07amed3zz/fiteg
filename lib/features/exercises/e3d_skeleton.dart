import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/motion_flag.dart';

/// A ring of dots chasing each other, drawn in code.
///
/// This is the one loading mark in the app: it replaces every old pack drawing
/// that used to flash before a 3D model appeared.
class DotsSpinner extends StatefulWidget {
  const DotsSpinner({
    super.key,
    this.size = 52,
    this.dots = 8,
    this.color = const Color(0xFFFF7A1A),
    this.still = false,
  });

  final double size;
  final int dots;
  final Color color;

  /// One fixed pose, for a screenshot or reduced motion.
  final bool still;

  @override
  State<DotsSpinner> createState() => _DotsSpinnerState();
}

class _DotsSpinnerState extends State<DotsSpinner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = widget.still || MotionFlag.freeze || (MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    if (reduce) {
      _c.stop();
      _c.value = 0;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dot = widget.size * 0.17;
    final ring = (widget.size - dot) / 2;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final turn = _c.value * 2 * math.pi;
          return Stack(
            children: [
              for (var i = 0; i < widget.dots; i++)
                Builder(
                  builder: (context) {
                    final a = turn + (i / widget.dots) * 2 * math.pi - math.pi / 2;
                    // The head of the chase is the brightest dot; the tail
                    // fades out, which is what makes it read as movement.
                    final fade = 1 - (i / widget.dots) * 0.85;
                    return Positioned(
                      left: widget.size / 2 + ring * math.cos(a) - dot / 2,
                      top: widget.size / 2 + ring * math.sin(a) - dot / 2,
                      child: Container(
                        width: dot,
                        height: dot,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: widget.color.withValues(alpha: fade),
                        ),
                      ),
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

/// What an exercise shows while its 3D model is not on screen yet: the app's
/// own dark ground and the loading ring. Never a drawing of a person.
class E3dSkeleton extends StatelessWidget {
  const E3dSkeleton({super.key, this.still = false});

  final bool still;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF14151A),
      child: Center(child: DotsSpinner(size: 56, still: still)),
    );
  }
}

/// The same plate at thumbnail size: a library row, a phase tile, a program row.
class E3dSkeletonTile extends StatelessWidget {
  const E3dSkeletonTile({super.key, this.size = 52, this.radius = 6, this.still = true});

  final double size;
  final double radius;
  final bool still;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFF14151A),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: DotsSpinner(size: size * 0.62, still: still),
    );
  }
}

/// The plate for a screen that will never get a model: no ring, because a ring
/// that never finishes reads as a broken load. Just the app's dark ground and a
/// faint figure.
class E3dPlaceholder extends StatelessWidget {
  const E3dPlaceholder({super.key, this.iconSize = 40});
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF14151A),
      child: Center(
        child: Icon(LucideIcons.personStanding, size: iconSize, color: Colors.white.withValues(alpha: 0.13)),
      ),
    );
  }
}

/// [E3dPlaceholder] at thumbnail size.
class E3dPlaceholderTile extends StatelessWidget {
  const E3dPlaceholderTile({super.key, this.size = 52, this.radius = 6});
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFF14151A),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(LucideIcons.personStanding, size: size * 0.40, color: Colors.white.withValues(alpha: 0.13)),
    );
  }
}
