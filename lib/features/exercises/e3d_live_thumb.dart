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
/// while the clip loads.
///
/// A list can hold a hundred of these, so the clip only runs while the row is
/// on screen and the list is at rest:
///
///  * rows outside the visible area stay on their poster, including the rows a
///    list keeps built in its cache margin above and below the viewport;
///  * every clip stops while the list is scrolling and starts again a moment
///    after it stops, so a flick never drags a dozen players along with it;
///  * reduced motion or [playing] false keeps the row on the poster.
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
  /// Off until the row has been measured once, so a row that is built off
  /// screen never starts a clip nobody can see.
  bool _onScreen = false;
  bool _scrolling = false;
  ValueNotifier<bool>? _scrollingNotifier;
  bool _measureQueued = false;

  @override
  void initState() {
    super.initState();
    _queueMeasure();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    final notifier = position?.isScrollingNotifier;
    if (notifier != _scrollingNotifier) {
      _scrollingNotifier?.removeListener(_queueMeasure);
      _scrollingNotifier = notifier;
      _scrollingNotifier?.addListener(_queueMeasure);
      _scrolling = notifier?.value ?? false;
    }
    _queueMeasure();
  }

  @override
  void dispose() {
    _scrollingNotifier?.removeListener(_queueMeasure);
    super.dispose();
  }

  /// Measures after the next frame: the row has to be laid out before its
  /// place on screen is known, and the list is laid out again whenever it
  /// scrolls or settles.
  void _queueMeasure() {
    if (_measureQueued) return;
    _measureQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureQueued = false;
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final viewport = Scrollable.maybeOf(context)?.context.findRenderObject() as RenderBox?;
      final screen = MediaQuery.maybeSizeOf(context);
      final window = viewport != null && viewport.hasSize
          ? viewport.localToGlobal(Offset.zero) & viewport.size
          : (screen == null ? null : Offset.zero & screen);
      final self = box.localToGlobal(Offset.zero) & box.size;
      final onScreen = window == null || self.overlaps(window);
      final scrolling = _scrollingNotifier?.value ?? false;
      if (onScreen != _onScreen || scrolling != _scrolling) {
        setState(() {
          _onScreen = onScreen;
          _scrolling = scrolling;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final id = kE3dExerciseIds[widget.slug];
    // The grid moves exactly like the exercise screen does: that screen plays
    // its model whatever the phone's animation setting says, so the rows do
    // too. Only a frozen capture (tests) keeps a row on its poster.
    final reduce = MotionFlag.freeze;
    final poster = 'assets/media/e3d_thumbs/${widget.slug}.webp';
    final play = widget.playing && !reduce && _onScreen && !_scrolling;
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
                      playing: play,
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
