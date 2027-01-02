import 'package:material_ui/material_ui.dart';

/// The backdrop behind the shell and the splash: one gym photograph under a
/// dark scrim, and nothing moving.
///
/// It used to loop a short video here. The app ships no video at all now: the
/// only movement anywhere is the 3D model on the exercise screen, so the
/// backdrop is the still and the bundle carries no clip, no decoder and no
/// player for it.
class HeroBackdrop extends StatelessWidget {
  const HeroBackdrop({super.key, this.scrim = 0.42});

  /// How dark the veil over the photograph is. The text sits on top of this.
  final double scrim;

  static const String poster = 'assets/bg/hero.jpg';

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          poster,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.low,
          gaplessPlayback: true,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: scrim + 0.16),
                Colors.black.withValues(alpha: scrim * 0.55),
                Colors.black.withValues(alpha: scrim * 0.7),
                Colors.black.withValues(alpha: scrim + 0.18),
              ],
              stops: const [0, 0.32, 0.68, 1],
            ),
          ),
        ),
      ],
    );
  }
}
