import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:lottie/lottie.dart';
import 'package:video_player/video_player.dart';

import '../../core/nav/route_observer.dart';
import '../../core/theme/tokens.dart';

/// Light "photo stage" behind the 3D clips (they are rendered on a near-white
/// backdrop, so a light plate keeps the cut-out looking intentional).
const Color _stageColor = Color(0xFFF4F0E8);

/// Exercise media panel.
///
/// When the exercise has a CC0 3D animation ([videoAsset]) the panel plays it
/// on a loop, muted, and pauses as soon as the screen is left or covered.
/// Otherwise it falls back to the three-frame CC BY-SA 4.0 illustrations,
/// animated by our own timer.
class ExerciseArt extends StatefulWidget {
  const ExerciseArt({
    super.key,
    required this.firstFrame,
    this.height = 230,
    this.animate = true,
    this.videoAsset,
    this.posterAsset,
    this.lottieAsset,
  });

  final String firstFrame;
  final double height;
  final bool animate;
  final String? videoAsset;
  final String? posterAsset;
  final String? lottieAsset;

  @override
  State<ExerciseArt> createState() => _ExerciseArtState();
}

class _ExerciseArtState extends State<ExerciseArt> {
  Timer? _timer;
  int _frame = 0;

  List<String> get _frames {
    final base = widget.firstFrame;
    if (!base.endsWith('/1.png')) return [base];
    return [for (var i = 1; i <= 3; i++) base.replaceFirst('/1.png', '/$i.png')];
  }

  @override
  void initState() {
    super.initState();
    if (widget.animate && widget.videoAsset == null && widget.lottieAsset == null && _frames.length > 1) {
      _timer = Timer.periodic(const Duration(milliseconds: 850), (_) {
        if (mounted) setState(() => _frame = (_frame + 1) % _frames.length);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final video = widget.videoAsset;
    final lottie = widget.lottieAsset;
    return Container(
      height: widget.height,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [scheme.primary.withValues(alpha: 0.16), scheme.primary.withValues(alpha: 0.03)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.20)),
      ),
      child: video != null
          ? _Anim3D(asset: video, poster: widget.posterAsset, fallbackFrame: widget.firstFrame)
          : lottie != null
          ? Padding(
              padding: const EdgeInsets.all(8),
              child: Lottie.asset(
                lottie,
                fit: BoxFit.contain,
                repeat: true,
                errorBuilder: (_, _, _) => _framesStack(),
              ),
            )
          : _framesStack(),
    );
  }

  Widget _framesStack() {
    return Stack(
              fit: StackFit.expand,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 420),
                  child: Padding(
                    key: ValueKey(_frame),
                    padding: const EdgeInsets.all(8),
                    child: Image.asset(_frames[_frame], fit: BoxFit.contain),
                  ),
                ),
              ],
            );
  }
}

/// Looping, muted 3D animation. The controller is created only when the panel
/// is actually built (the detail screen), so nothing is decoded before then.
class _Anim3D extends StatefulWidget {
  const _Anim3D({required this.asset, this.poster, required this.fallbackFrame});
  final String asset;
  final String? poster;
  final String fallbackFrame;

  @override
  State<_Anim3D> createState() => _Anim3DState();
}

class _Anim3DState extends State<_Anim3D> with WidgetsBindingObserver, RouteAware {
  VideoPlayerController? _controller;
  bool _failed = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _start() async {
    try {
      final c = VideoPlayerController.asset(widget.asset);
      await c.setLooping(true);
      await c.setVolume(0);
      await c.initialize();
      if (!mounted) {
        await c.dispose();
        return;
      }
      _controller = c;
      setState(() => _ready = true);
      await c.play();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) appRouteObserver.subscribe(this, route);
  }

  @override
  void didPushNext() => _controller?.pause();

  @override
  void didPopNext() => _controller?.play();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _controller;
    if (c == null) return;
    if (state == AppLifecycleState.resumed) {
      c.play();
    } else {
      c.pause();
    }
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  Widget _still() {
    final poster = widget.poster;
    if (poster != null) {
      return Image.asset(
        poster,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Image.asset(widget.fallbackFrame, fit: BoxFit.contain),
      );
    }
    return Image.asset(widget.fallbackFrame, fit: BoxFit.contain);
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final playing = _ready && c != null && c.value.isInitialized && !_failed;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.all(10),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: _stageColor,
        borderRadius: BorderRadius.circular(Radii.card - 6),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.55), width: 1.2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.card - 12),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (playing)
              Center(
                child: AspectRatio(
                  aspectRatio: c.value.aspectRatio == 0 ? 1 : c.value.aspectRatio,
                  child: VideoPlayer(c),
                ),
              )
            else
              Padding(padding: const EdgeInsets.all(4), child: _still()),
            if (playing)
              Positioned(
                left: 8,
                bottom: 8,
                child: _Badge(label: '3D'),
              ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.primary,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
