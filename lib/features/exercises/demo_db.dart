import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import 'e3d_map.dart';
import 'e3d_skeleton.dart';

/// One frame shape for every exercise row: the exercise's own 3D model, one
/// still frame of it.
class DemoFrame extends StatelessWidget {
  const DemoFrame({super.key, required this.slug, this.size = 62, this.playing = true});

  final String slug;
  final double size;

  /// False while the list is scrolling, so a flick never fights the players.
  final bool playing;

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
      // One still frame per row, never a sequence: the library holds 114 rows
      // and a list that decodes frames for each of them is what made a flick
      // through it crawl. The exercise screen keeps the animation.
      child: ExerciseStill(slug: slug, size: size - 8, radius: Radii.chip - 5),
    );
  }
}

/// The row's picture: the exercise's own model, one frame, sized for a
/// thumbnail. Falls back to the animated poster and then to the placeholder
/// tile, so a row is never empty.
///
/// Every list that shows an exercise row uses this one widget, so the rule is
/// the same in the library and inside a program day: one still, nothing
/// playing.
class ExerciseStill extends StatelessWidget {
  const ExerciseStill({super.key, required this.slug, required this.size, required this.radius});

  final String slug;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final id = kE3dExerciseIds[slug];
    if (id == null) return E3dPlaceholderTile(size: size, radius: radius);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: Image.asset(
          'assets/media/e3d_stills/$slug.webp',
          fit: BoxFit.contain,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => Image.asset(
            'assets/media/e3d_thumbs/$slug.webp',
            fit: BoxFit.contain,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => E3dPlaceholderTile(size: size, radius: radius),
          ),
        ),
      ),
    );
  }
}
