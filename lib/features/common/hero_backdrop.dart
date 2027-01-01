import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/motion_flag.dart';

/// The moving backdrop: the gym loop plays muted under a dark scrim, with the
/// still photograph underneath it so there is never an empty frame while the
/// clip loads.
///
/// The clip pauses when the app goes to the background and when the screen it
/// sits on is no longer the current route, so it never burns battery off
/// screen. With reduced motion (and in the screenshot harness) it stays on the
/// still, which is what the capture shows.
class HeroBackdrop extends StatefulWidget {
  const HeroBackdrop({super.key, this.scrim = 0.42});

  /// How dark the veil over the clip is. The text sits on top of this.
  final double scrim;

  static const String poster = 'assets/bg/hero.jpg';
  static const String clip = 'assets/bg/hero_loop.mp4';

  @override
  State<HeroBackdrop> createState() => _HeroBackdropState();
}

class _HeroBackdropState extends State<HeroBackdrop> with WidgetsBindingObserver {
  VideoPlayerController? _video;
  bool _ready = false;
  bool _routeVisible = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (MotionFlag.freeze) return;
    _start();
  }

  Future<void> _start() async {
    final controller = VideoPlayerController.asset(HeroBackdrop.clip);
    _video = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(0);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _ready = true);
      if (_routeVisible) await controller.play();
    } catch (_) {
      // A device that cannot decode the clip keeps the still photograph: the
      // screen must never come up empty.
      await controller.dispose();
      _video = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = ModalRoute.of(context)?.isCurrent ?? true;
    if (visible != _routeVisible) {
      _routeVisible = visible;
      _sync();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _sync();
    } else {
      _video?.pause();
    }
  }

  void _sync() {
    final video = _video;
    if (video == null || !_ready) return;
    final visible = _routeVisible && (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed);
    if (visible) {
      video.play();
    } else {
      video.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final video = _video;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Poster first: it is the frame he sees during the first load and the
        // permanent backdrop on devices that refuse the clip.
        Image.asset(HeroBackdrop.poster, fit: BoxFit.cover, filterQuality: FilterQuality.low),
        if (video != null && _ready)
          FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: video.value.size.width,
              height: video.value.size.height,
              child: VideoPlayer(video),
            ),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: widget.scrim + 0.16),
                Colors.black.withValues(alpha: widget.scrim * 0.55),
                Colors.black.withValues(alpha: widget.scrim * 0.7),
                Colors.black.withValues(alpha: widget.scrim + 0.18),
              ],
              stops: const [0, 0.32, 0.68, 1],
            ),
          ),
        ),
      ],
    );
  }
}
