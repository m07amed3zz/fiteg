import 'package:material_ui/material_ui.dart';

import '../../core/motion_flag.dart';
import '../common/hero_backdrop.dart';

/// The launch screen: a solid orange field, then the FitEG wordmark settles in
/// with a bar filling under it.
///
/// Everything is drawn: no image, no video, so it stays sharp at any density
/// and costs almost nothing on a cold start. The bar is not decoration on a
/// timer: it follows the app's own work through [ready], fills to the end when
/// that work is done, and the screen hands over at that moment - never sitting
/// at 99% while the app is already waiting.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onDone, this.error, this.onRetry, this.ready = false});

  /// Called once the bar has filled and the app's own work is finished.
  final VoidCallback onDone;
  final Object? error;
  final VoidCallback? onRetry;

  /// True when the database and the settings are loaded. The bar fills to the
  /// end and the screen hands over as soon as this turns true.
  final bool ready;

  static const Color charcoal = Color(0xFF0B0A08);
  static const Color cream = Color(0xFFF3ECE2);
  static const Color amber = Color(0xFFE8A33D);
  /// The scene: the illustration half of a program cover, which is the app's
  /// own dark gym art — no new artwork, no video.
  static const String scene = 'assets/bg/hero.jpg';

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  /// The shortest the screen may stay up, so a fast start still shows the bar
  /// move instead of cutting it off before it is seen.
  static const Duration _minOnScreen = Duration(milliseconds: 700);

  late final AnimationController _c = AnimationController(
    vsync: this,
    // A slow move, not a snap: the reel's camera push, held for the whole
    // splash rather than looping.
    duration: const Duration(milliseconds: 3200),
  );

  /// The wordmark and the bar settling in, short enough that a fast start is
  /// not held back by them.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  /// The bar itself, 0 to 1.
  late final AnimationController _bar = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  final DateTime _openedAt = DateTime.now();
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    if (MotionFlag.freeze) {
      // Screenshots and reduced-motion launches: hold the scene still, show
      // the bar full, and hand over straight away.
      _c.value = 1;
      _intro.value = 1;
      _bar.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onDone());
      return;
    }
    _c.forward();
    _intro.forward();
    // While the app is still working the bar keeps moving - it creeps toward
    // the end and holds there, so it never looks stuck at a fixed point.
    _bar.animateTo(0.9, duration: const Duration(milliseconds: 2400), curve: Curves.easeOutCubic);
    if (widget.ready) _finish();
  }

  @override
  void didUpdateWidget(SplashScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ready && !oldWidget.ready) _finish();
  }

  /// Fills the bar to the end, waits out the minimum, and hands over.
  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final double from = _bar.value;
    await _bar.animateTo(
      1,
      duration: Duration(milliseconds: 140 + (420 * (1 - from)).round()),
      curve: Curves.easeOut,
    );
    if (!mounted) return;
    final Duration shown = DateTime.now().difference(_openedAt);
    if (shown < _minOnScreen) {
      await Future<void>.delayed(_minOnScreen - shown);
      if (!mounted) return;
    }
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    _intro.dispose();
    _bar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SplashScreen.charcoal,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // One image, one slow transform: a dolly push-in with a gentle
          // drift, the way the reference reel moves. No video, no per-frame
          // work beyond the transform.
          AnimatedBuilder(
            animation: _c,
            builder: (context, child) {
              final t = Curves.easeInOut.transform(_c.value);
              return Transform.scale(
                scale: 1.0 + 0.16 * t,
                child: Transform.translate(offset: Offset(-14 + 28 * t, 10 - 20 * t), child: child),
              );
            },
            child: const HeroBackdrop(scrim: 0.34),
          ),
          // The amber rim light that makes the scene cinematic.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  // Light enough at the top that the gym photo actually
                  // reads on a phone; the wordmark sits on a darker middle.
                  SplashScreen.charcoal.withValues(alpha: 0.10),
                  SplashScreen.charcoal.withValues(alpha: 0.55),
                  SplashScreen.charcoal.withValues(alpha: 0.92),
                ],
                stops: const [0, 0.58, 1],
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, 0.55),
                radius: 0.85,
                colors: [SplashScreen.amber.withValues(alpha: 0.22), Colors.transparent],
              ),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FadeTransition(
                  opacity: CurvedAnimation(parent: _intro, curve: Curves.easeOut),
                  child: const Text(
                    'FitEG',
                    style: TextStyle(
                      color: SplashScreen.cream,
                      fontSize: 46,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      height: 1,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                // The bar takes the place the fixed line had, the same width on
                // the same phone, and scales with the screen instead of sitting
                // at one pixel size.
                FadeTransition(
                  opacity: CurvedAnimation(parent: _intro, curve: Curves.easeOut),
                  child: _LaunchBar(progress: _bar),
                ),
              ],
            ),
          ),
          if (widget.error != null)
            Align(
              alignment: const Alignment(0, 0.75),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('تعذّر تجهيز البيانات', style: TextStyle(color: SplashScreen.cream, fontSize: 13)),
                  TextButton(
                    onPressed: widget.onRetry,
                    child: const Text('إعادة المحاولة', style: TextStyle(color: SplashScreen.amber)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}


/// The launch bar: a track the width of the old fixed line, filled from the
/// left with the app's orange to yellow gradient, rounded at both ends.
class _LaunchBar extends StatelessWidget {
  const _LaunchBar({required this.progress});

  final Animation<double> progress;

  static const Color from = Color(0xFFF0812E);
  static const Color to = Color(0xFFFFC93C);

  @override
  Widget build(BuildContext context) {
    // Relative to the screen, not a fixed pixel width: the old line was 54 of
    // a 390 phone's width, so the bar keeps that share and grows with the
    // screen.
    final double width = (MediaQuery.sizeOf(context).width * 0.14).clamp(48.0, 130.0).toDouble();
    const double height = 4;
    return SizedBox(
      key: const ValueKey<String>('launch-bar-track'),
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: SplashScreen.cream.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(height / 2),
        ),
        child: AnimatedBuilder(
          animation: progress,
          builder: (BuildContext context, Widget? child) {
            final double value = progress.value.clamp(0.0, 1.0).toDouble();
            return Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                key: const ValueKey<String>('launch-bar-fill'),
                width: width * value,
                height: height,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: <Color>[from, to]),
                    borderRadius: BorderRadius.circular(height / 2),
                    boxShadow: <BoxShadow>[
                      BoxShadow(color: to.withValues(alpha: 0.45), blurRadius: 9, spreadRadius: 1),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
