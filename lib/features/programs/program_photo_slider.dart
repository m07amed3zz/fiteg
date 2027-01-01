import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion_flag.dart';

/// A program card's photos, one at a time, with an arrow on each side.
///
/// Pressing an arrow slides the next photo in from its side and fades the old
/// one out, so the card reads as flipping rather than swapping. The arrows sit
/// on the card itself and only appear when there is more than one photo, so a
/// single photo card is just a photo.
class ProgramPhotoSlider extends StatefulWidget {
  const ProgramPhotoSlider({
    super.key,
    required this.photos,
    required this.arabic,
  });

  final List<String> photos;
  final bool arabic;

  @override
  State<ProgramPhotoSlider> createState() => _ProgramPhotoSliderState();
}

class _ProgramPhotoSliderState extends State<ProgramPhotoSlider> {
  int _index = 0;

  /// Which way the last move went, so the slide comes from the side the
  /// finger pressed.
  int _direction = 1;

  @override
  void didUpdateWidget(ProgramPhotoSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The list can shrink under us — a card whose second language has no photo
    // yet, or a rebuilt card with one picture — and an index left at 1 would
    // read past the end of it. Snap back to the last photo that exists.
    if (_index >= widget.photos.length) {
      _index = widget.photos.isEmpty ? 0 : widget.photos.length - 1;
    }
  }

  void _go(int delta) {
    final count = widget.photos.length;
    if (count < 2) return;
    setState(() {
      _direction = delta;
      _index = (_index + delta) % count;
      if (_index < 0) _index += count;
    });
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    if (photos.isEmpty) return const SizedBox.shrink();
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final multi = photos.length > 1;
    // Belt and braces: build only ever reads a photo that is there.
    final index = _index < photos.length ? _index : photos.length - 1;
    final duration = MotionFlag.freeze ? Duration.zero : const Duration(milliseconds: 320);
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(
          child: AnimatedSwitcher(
            duration: duration,
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            layoutBuilder: (current, previous) => Stack(
              fit: StackFit.expand,
              children: [...previous, if (current != null) current],
            ),
            transitionBuilder: (child, animation) {
              final incoming = (child.key as ValueKey<int>?)?.value == index;
              // The photo that leaves travels the other way, so the two cross
              // instead of chasing each other.
              final from = (rtl ? -1.0 : 1.0) * _direction * (incoming ? 1 : -1);
              return ClipRect(
                child: SlideTransition(
                  position: Tween(begin: Offset(from, 0), end: Offset.zero).animate(animation),
                  child: FadeTransition(opacity: animation, child: child),
                ),
              );
            },
            child: Image.asset(
              photos[index],
              key: ValueKey<int>(index),
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          ),
        ),
        if (multi) ...[
          PositionedDirectional(
            start: 8,
            top: 0,
            bottom: 0,
            child: Center(
              child: _SliderArrow(
                icon: rtl ? LucideIcons.chevronRight : LucideIcons.chevronLeft,
                label: widget.arabic ? 'الصورة السابقة' : 'Previous photo',
                onTap: () => _go(-1),
              ),
            ),
          ),
          PositionedDirectional(
            end: 8,
            top: 0,
            bottom: 0,
            child: Center(
              child: _SliderArrow(
                icon: rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight,
                label: widget.arabic ? 'الصورة التالية' : 'Next photo',
                onTap: () => _go(1),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SliderArrow extends StatelessWidget {
  const _SliderArrow({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 28,
        child: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Icon(icon, size: 18, color: Colors.white),
        ),
      ),
    );
  }
}
