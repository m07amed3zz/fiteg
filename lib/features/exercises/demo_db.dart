import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import 'e3d_live_thumb.dart';

/// One frame shape for every exercise row: the exercise's own 3D model, playing.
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
      child: LiveModelThumb(slug: slug, size: size - 8, playing: playing, radius: Radii.chip - 5),
    );
  }
}
