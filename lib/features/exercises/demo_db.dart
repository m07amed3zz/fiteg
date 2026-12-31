import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import 'e3d_map.dart';

/// One frame shape for every exercise row: the 3D still, or the fallback.
class DemoFrame extends StatelessWidget {
  const DemoFrame({super.key, required this.slug, this.size = 62, required this.fallback});

  final String slug;
  final double size;

  /// Drawn inside a dark tile when there is no 3D model.
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    // The library row shows the exercise's own 3D model, so the list, the
    // hero player and the phase cards are one and the same figure.
    if (kE3dExerciseIds[slug] != null) {
      return _ModelThumb(slug: slug, size: size, fallback: fallback);
    }
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F4EF),
        borderRadius: BorderRadius.circular(Radii.chip),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.chip - 5),
        child: Container(color: const Color(0xFF101114), child: fallback),
      ),
    );
  }
}

/// A still of the exercise's 3D model, rendered from the same clip the hero
/// plays (see test/e3d_frames_test.dart). Shows the fallback when
/// the render is missing, so a row is never empty.
class _ModelThumb extends StatelessWidget {
  const _ModelThumb({required this.slug, required this.size, required this.fallback});

  final String slug;
  final double size;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F4EF),
        borderRadius: BorderRadius.circular(Radii.chip),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.chip - 5),
        child: Image.asset(
          'assets/media/e3d_thumbs/$slug.webp',
          gaplessPlayback: true,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => fallback,
        ),
      ),
    );
  }
}
