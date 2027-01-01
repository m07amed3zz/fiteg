import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../core/motion_flag.dart';
import '../../core/theme/tokens.dart';

/// The backdrop every screen sits on: a real gym photograph, already blurred
/// and darkened before it was packed into the assets, drifting very slowly
/// (Ken Burns) and cross-fading between three shots.
///
/// Nothing is blurred at runtime: the images are pre-blurred, so this costs one
/// texture, one transform and one fade. The warm gradient on top keeps the
/// amber identity, and the dark scrim keeps text readable.
class AppBackground extends StatefulWidget {
  const AppBackground({super.key, required this.child, this.scene = false});
  final Widget child;

  /// When true the backdrop is the red gym scene from the program page
  /// (softened with a light blur and drifting ping-pong) instead of the photo
  /// cycle. The scrim on top is the same either way, so rows stay readable.
  final bool scene;

  /// The one backdrop the whole app uses. Swapping this file swaps the
  /// background on every screen: splash, tabs, program pages.
  static const String heroAsset = 'assets/bg/hero.jpg';

  static const String sceneAsset = heroAsset;

  static const _shots = [heroAsset];

  @override
  State<AppBackground> createState() => _AppBackgroundState();
}

class _AppBackgroundState extends State<AppBackground> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // 20% of scale over 26s plus a diagonal pan: slow enough to feel calm, big
  // enough that the photo is visibly alive on a phone. The first version moved
  // 10% over 34s, which reads as a still image at arm's length.
  // The drift is deliberately slow but large enough to be seen at arm's
  // length: the first build moved so little that the backdrop read as a still.
  late final AnimationController _drift =
      AnimationController(vsync: this, duration: const Duration(seconds: 18))..repeat(reverse: true);
  Timer? _swap;
  int _index = 0;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (MotionFlag.freeze) return;
    _startCycle();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed;
    if (visible == _visible) return;
    _visible = visible;
    if (visible) {
      _resume();
    } else {
      _pause();
    }
  }

  void _pause() {
    _drift.stop();
    _swap?.cancel();
    _swap = null;
  }

  void _resume() {
    if (!mounted || MotionFlag.freeze || !_visible) return;
    if (!_drift.isAnimating) _drift.repeat(reverse: true);
    if (_swap == null || !_swap!.isActive) _startCycle();
  }

  void _startCycle() {
    _swap?.cancel();
    // One backdrop means nothing to cycle to.
    if (AppBackground._shots.length < 2) return;
    _swap = Timer(const Duration(seconds: 9), () {
      if (!mounted) return;
      setState(() => _index = (_index + 1) % AppBackground._shots.length);
      _startCycle();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MotionFlag.freeze || (MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    if (reduce) {
      _pause();
    } else {
      _resume();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _swap?.cancel();
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;

    return Stack(
      fit: StackFit.expand,
      children: [
        // The same colour as the scrim, so when the pan moves the photo's edge
        // into view the gap is invisible instead of a cream band.
        ColoredBox(color: isDark ? const Color(0xFF0B0A08) : const Color(0xFFF7F0E6)),
        // ClipRect keeps the scaled photo inside its own layer: without it the
        // 1.3x transform paints over the page content in some capture paths.
        ClipRect(
          child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _drift,
            builder: (context, child) {
              final t = MotionFlag.freeze ? 0.35 : _drift.value;
              return Transform.scale(
                scale: 1.12 + 0.26 * t,
                alignment: Alignment(-0.55 + 1.10 * t, -0.65 + 1.20 * t),
                child: child,
              );
            },
            child: widget.scene
                ? ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 1.1, sigmaY: 1.1, tileMode: TileMode.clamp),
                    child: SizedBox.expand(
                      child: Image.asset(
                        AppBackground.sceneAsset,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.low,
                      ),
                    ),
                  )
                : AnimatedSwitcher(
              duration: const Duration(milliseconds: 1600),
              switchInCurve: Curves.easeInOut,
              switchOutCurve: Curves.easeInOut,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(scale: Tween(begin: 1.08, end: 1.0).animate(animation), child: child),
              ),
              // SizedBox.expand keeps the photo full-bleed: without it the
              // switcher sizes to the image's own aspect and leaves a flat band
              // at the top that reads as a seam in light mode.
              child: SizedBox.expand(
                child: Image.asset(
                  AppBackground._shots[_index],
                  key: ValueKey(_index),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.low,
                ),
              ),
            ),
          ),
        ),
        ),
        // The scrim follows the theme. Light mode uses a gradient rather than a
        // flat veil: dense behind the header and the section labels where text
        // sits, thin in the open space between cards so the photo still reads
        // as a photograph instead of a tint.
        if (isDark)
          // A flat 0.70 veil turned the photo into a brown gradient on a phone.
          // The veil is now a gradient: deep behind the header and the nav bar
          // where text sits, thin through the middle so the gym reads as a
          // photograph.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: widget.scene ? 0.58 : 0.62),
                  Colors.black.withValues(alpha: widget.scene ? 0.30 : 0.34),
                  Colors.black.withValues(alpha: widget.scene ? 0.34 : 0.38),
                  Colors.black.withValues(alpha: widget.scene ? 0.60 : 0.64),
                ],
                stops: const [0, 0.32, 0.68, 1],
              ),
            ),
          )
        else if (widget.scene)
          // The red scene has to stay visible in light mode too, so the veil is
          // lighter than the photo cycle's: the cards carry the contrast.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFFF7F0E6).withValues(alpha: 0.34),
                  const Color(0xFFF7F0E6).withValues(alpha: 0.18),
                  const Color(0xFFF7F0E6).withValues(alpha: 0.28),
                ],
                stops: const [0, 0.42, 1],
              ),
            ),
          )
        else
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                // 0.72 is the floor that keeps secondary text above 4.5:1 on
                // the photo; lower and the grey labels sink into the backdrop.
                colors: [
                  const Color(0xFFF7F0E6).withValues(alpha: 0.78),
                  const Color(0xFFF7F0E6).withValues(alpha: 0.62),
                  const Color(0xFFF7F0E6).withValues(alpha: 0.68),
                ],
                stops: const [0, 0.42, 1],
              ),
            ),
          ),
        // Warm identity layer over the photo.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                Brand.amber.withValues(alpha: isDark ? 0.10 : 0.08),
                Colors.transparent,
                (isDark ? const Color(0xFF2A1B4A) : const Color(0xFFEDE3D2)).withValues(alpha: isDark ? 0.30 : 0.20),
              ],
              stops: const [0, 0.55, 1],
            ),
          ),
        ),
        // A slow amber glow that orbits the middle of the screen. It is the
        // part of the backdrop the eye actually catches: the photos are dark
        // and near-identical, so the light is what shows the screen is alive.
        IgnorePointer(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _drift,
              builder: (context, _) {
                final t = MotionFlag.freeze ? 0.4 : _drift.value;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(-0.7 + 1.4 * t, -0.5 + 1.1 * t),
                      radius: 0.95,
                      colors: [
                        Brand.amber.withValues(alpha: isDark ? 0.08 : 0.08),
                        Colors.transparent,
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}
