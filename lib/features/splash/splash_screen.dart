import 'package:material_ui/material_ui.dart';

import '../../core/motion_flag.dart';

/// The launch screen: a solid orange field, then the FIT+ wordmark builds
/// letter by letter and the tagline settles under it, in about two seconds.
///
/// Everything is drawn: no image, no video, one animation controller driving
/// four intervals, so it stays sharp at any density and costs almost nothing
/// on a cold start.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onDone, this.error, this.onRetry});

  /// Called once the mark has finished building.
  final VoidCallback onDone;
  final Object? error;
  final VoidCallback? onRetry;

  static const Color charcoal = Color(0xFF0B0A08);
  static const Color cream = Color(0xFFF3ECE2);
  static const Color amber = Color(0xFFE8A33D);
  /// The scene: the illustration half of a program cover, which is the app's
  /// own dark gym art — no new artwork, no video.
  static const String scene = 'assets/bg/program_scene.jpg';

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    // A slow move, not a snap: the reel's camera push, held for the whole
    // splash rather than looping.
    duration: const Duration(milliseconds: 3200),
  );

  @override
  void initState() {
    super.initState();
    if (MotionFlag.freeze) {
      // Screenshots and reduced-motion launches: hold the scene still and hand
      // over straight away.
      _c.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onDone());
      return;
    }
    _c.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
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
            child: Image.asset(
              SplashScreen.scene,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              cacheWidth: 1200,
            ),
          ),
          // The scrim and the amber rim light that make the scene cinematic.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  // Light enough at the top that the gym photo actually
                  // reads on a phone; the wordmark sits on a darker middle.
                  SplashScreen.charcoal.withValues(alpha: 0.18),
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
                  opacity: CurvedAnimation(parent: _c, curve: const Interval(0, 0.35, curve: Curves.easeOut)),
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
                ScaleTransition(
                  scale: Tween<double>(begin: 0, end: 1)
                      .animate(CurvedAnimation(parent: _c, curve: const Interval(0.25, 0.6, curve: Curves.easeOutCubic))),
                  child: Container(
                    width: 54,
                    height: 3,
                    decoration: BoxDecoration(
                      color: SplashScreen.amber,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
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
