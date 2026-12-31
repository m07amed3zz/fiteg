import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/motion_flag.dart';
import '../../core/theme/tokens.dart';

/// The pack's line-art card, animated: the three frames of an exercise are
/// cycled with a short cross-fade. Shown whole (never cropped, never tinted)
/// on its own dark plate, so the white line art reads in both themes.
class ArtFrames extends StatefulWidget {
  const ArtFrames({
    super.key,
    required this.mediaPath,
    this.size,
    this.radius = Radii.chip,
    this.padding = 6,
    this.tile,
    this.animate = true,
    this.fit = BoxFit.contain,
    this.frameCount = 3,
    this.holdMs = 780,
  });

  /// `assets/art/<slug>/1.webp`. The other frames are resolved from it.
  final String? mediaPath;
  final double? size;
  final double radius;
  final double padding;
  final Color? tile;
  final bool animate;
  final BoxFit fit;

  /// How many frames sit beside frame 1 in the same folder.
  final int frameCount;

  /// How long each frame is held before the cross-fade to the next.
  final int holdMs;

  @override
  State<ArtFrames> createState() => _ArtFramesState();
}

class _ArtFramesState extends State<ArtFrames> with WidgetsBindingObserver {
  static const Color _plate = Color(0xFF101114);
  static const Color _plateTop = Color(0xFF1B1D22);

  Timer? _timer;
  int _frame = 0;

  List<String> get _frames {
    final base = widget.mediaPath;
    if (base == null || base.isEmpty) return const [];
    if (base.endsWith('/1.webp')) {
      return [for (var i = 1; i <= widget.frameCount; i++) base.replaceFirst('/1.webp', '/$i.webp')];
    }
    if (base.endsWith('_1.webp')) {
      return [for (var i = 1; i <= widget.frameCount; i++) base.replaceFirst('_1.webp', '_$i.webp')];
    }
    return [base];
  }

  bool get _motionOff => MotionFlag.freeze || (MediaQuery.maybeOf(context)?.disableAnimations ?? false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restart();
  }

  void _restart() {
    _timer?.cancel();
    _timer = null;
    if (!widget.animate || _frames.length < 2 || _motionOff) return;
    _timer = Timer.periodic(Duration(milliseconds: widget.holdMs), (_) {
      if (mounted) setState(() => _frame = (_frame + 1) % _frames.length);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _restart();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final frames = _frames;
    final radius = BorderRadius.circular(widget.radius);
    final plate = widget.tile;
    return Container(
      width: widget.size,
      height: widget.size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: plate == null
            ? const LinearGradient(colors: [_plateTop, _plate], begin: Alignment.topCenter, end: Alignment.bottomCenter)
            : null,
        color: plate,
        borderRadius: radius,
        border: plate == null ? Border.all(color: Colors.white.withValues(alpha: 0.10)) : null,
      ),
      child: frames.isEmpty
          ? const SizedBox.shrink()
          : Padding(
              padding: EdgeInsets.all(widget.padding),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                // The drawings ship on white paper. Multiplying by the card's
                // paper tone turns that white into the card itself, so the art
                // reads on light and dark cards alike instead of sitting in a
                // white square.
                child: ColorFiltered(
                  colorFilter: const ColorFilter.mode(Color(0xFFF6EFE4), BlendMode.multiply),
                  child: Image.asset(
                  frames[_frame % frames.length],
                  key: ValueKey(_frame),
                  fit: widget.fit,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, _, _) => Image.asset(
                    frames.first,
                    fit: widget.fit,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                  ),
                ),
              ),
            ),
    );
  }
}
