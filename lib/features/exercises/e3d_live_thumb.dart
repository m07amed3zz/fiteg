import 'package:exercise_player_3d/exercise_player_3d.dart' hide Exercise;
import 'package:material_ui/material_ui.dart';

import '../../core/motion_flag.dart';
import '../../core/theme/tokens.dart';
import 'e3d_map.dart';
import 'e3d_skeleton.dart';
import 'e3d_theme.dart';

/// The one data source every player in the app reads.
final AssetExerciseDataSource e3dSource = AssetExerciseDataSource(prefix: 'assets/e3d');

/// A row's exercise, playing.
///
/// It is the same clip, the same studio and the same accent as the exercise
/// screen, so the list shows the exercise itself and not a drawing of it. The
/// still of the model sits underneath as the poster, so a row is never empty
/// while the clip loads, and playback stops whenever [playing] is false (the
/// list passes false while it is scrolling) or motion is reduced.
class LiveModelThumb extends StatefulWidget {
  const LiveModelThumb({
    super.key,
    required this.slug,
    this.size = 62,
    this.playing = true,
    this.radius = 0,
  });

  final String slug;
  final double size;
  final bool playing;
  final double radius;

  @override
  State<LiveModelThumb> createState() => _LiveModelThumbState();
}

class _LiveModelThumbState extends State<LiveModelThumb> {
  @override
  Widget build(BuildContext context) {
    final id = kE3dExerciseIds[widget.slug];
    final reduce = MotionFlag.freeze || (MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    final poster = 'assets/media/e3d_thumbs/${widget.slug}.webp';
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: id == null
            ? E3dPlaceholderTile(size: widget.size, radius: widget.radius)
            : Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    poster,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => E3dPlaceholderTile(size: widget.size, radius: widget.radius),
                  ),
                  RepaintBoundary(
                    child: ExercisePlayer3D(
                      dataSource: e3dSource,
                      exerciseId: id,
                      theme: kE3dTheme,
                      accent: kE3dAccent,
                      playing: widget.playing && !reduce,
                      loadingBuilder: (context) => const SizedBox.shrink(),
                      errorBuilder: (context, error) => const SizedBox.shrink(),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
