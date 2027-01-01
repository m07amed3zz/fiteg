import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import 'e3d_map.dart';
import 'e3d_skeleton.dart';

/// One frame shape for every exercise row: the 3D still, or the fallback.
class DemoFrame extends StatelessWidget {
  const DemoFrame({super.key, required this.slug, this.size = 62});

  final String slug;
  final double size;

  @override
  Widget build(BuildContext context) {
    // The library row shows the exercise's own 3D model, so the list, the
    // hero player and the phase cards are one and the same figure.
    if (kE3dExerciseIds[slug] != null) {
      return _ModelThumb(slug: slug, size: size);
    }
    // No model for this exercise: the same loading plate every other row
    // uses, never an old drawing.
    return E3dPlaceholderTile(size: size, radius: Radii.chip);
  }
}

/// A still of the exercise's 3D model, rendered from the same clip the hero
/// plays (see test/e3d_frames_test.dart). Shows the fallback when
/// the render is missing, so a row is never empty.
class _ModelThumb extends StatelessWidget {
  const _ModelThumb({required this.slug, required this.size});

  final String slug;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        // The row's plate is the screen's own dark ground: a cream frame around
        // a dark 3D still read as the old light design coming back.
        color: const Color(0xFF14151A),
        borderRadius: BorderRadius.circular(Radii.chip),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.chip - 5),
        child: Image.asset(
          'assets/media/e3d_thumbs/$slug.webp',
          gaplessPlayback: true,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => E3dPlaceholderTile(size: size - 8, radius: Radii.chip - 5),
        ),
      ),
    );
  }
}
