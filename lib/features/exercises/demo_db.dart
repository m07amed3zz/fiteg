import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/theme/tokens.dart';
import 'e3d_map.dart';

/// Which exercises have a bundled animated demo, and where its asset lives.
///
/// The clips come from ExerciseDB / AscendAPI (personal, non-commercial use,
/// attribution in the app's about screen and LICENSE). They ship inside the
/// app so a demo works with no network.
class DemoDb {
  DemoDb._();

  static Map<String, String>? _index;

  static Future<void> ensureLoaded() async {
    if (_index != null) return;
    try {
      final raw = await rootBundle.loadString('assets/seed/demo_index.json');
      final map = json.decode(raw) as Map<String, dynamic>;
      final exercises = map['exercises'];
      _index = {
        if (exercises is Map)
          for (final entry in exercises.entries)
            if (entry.value is String) entry.key as String: entry.value as String,
      };
    } catch (_) {
      _index = const {};
    }
  }

  /// Asset path of this exercise's demo clip, or null when it has none.
  static String? assetFor(String slug) {
    final path = _index?[slug];
    return (path != null && path.isNotEmpty) ? path : null;
  }

  static bool hasDemo(String slug) => assetFor(slug) != null;

  /// The still frames pulled out of the clip (start, middle, end), for the
  /// phase cards on the detail screen: `assets/media/edb_frames/<id>_1.webp`.
  static String? frameAt(String slug, int index) {
    final path = assetFor(slug);
    if (path == null) return null;
    final file = path.split('/').last;
    final dot = file.lastIndexOf('.');
    final id = dot > 0 ? file.substring(0, dot) : file;
    return 'assets/media/edb_frames/${id}_$index.webp';
  }

  /// Every slug that has a bundled demo. Empty until [ensureLoaded] runs.
  static Iterable<String> get slugs => _index?.keys ?? const <String>[];
}

/// The demo clip, small, on its own light plate.
///
/// ExerciseDB frames are 180x180 line drawings on white; stretched to fill a
/// card they look soft, so they are always drawn at their own aspect inside a
/// quiet plate and never cropped.
class DemoThumb extends StatelessWidget {
  const DemoThumb({super.key, required this.slug, this.size = 62, this.padding = 4});

  final String slug;
  final double size;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final path = DemoDb.assetFor(slug);
    if (path == null) return SizedBox(width: size, height: size);
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F4EF),
        borderRadius: BorderRadius.circular(Radii.chip),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
      ),
      child: Image.asset(path, fit: BoxFit.contain, filterQuality: FilterQuality.medium, gaplessPlayback: true),
    );
  }
}

/// One frame shape for every exercise row: a demo clip or the app's own line
/// art, both inside the same light plate so a list is not a visual mix.
class DemoFrame extends StatelessWidget {
  const DemoFrame({super.key, required this.slug, this.size = 62, required this.fallback});

  final String slug;
  final double size;

  /// Drawn inside a dark tile when there is no clip: the line art is white.
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    // The library row shows the exercise's own 3D model, so the list, the
    // hero player and the phase cards are one and the same figure.
    if (kE3dExerciseIds[slug] != null) {
      return _ModelThumb(slug: slug, size: size, fallback: fallback);
    }
    if (DemoDb.hasDemo(slug)) return DemoThumb(slug: slug, size: size);
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F4EF),
        borderRadius: BorderRadius.circular(Radii.chip),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.chip - 5),
        child: Container(color: const Color(0xFF101114), child: fallback),
      ),
    );
  }
}

/// A still of the exercise's 3D model, rendered from the same clip the hero
/// plays (see test/e3d_frames_test.dart). Falls back to the older frame when
/// the render is missing, so a row is never empty.
class _ModelThumb extends StatelessWidget {
  const _ModelThumb({required this.slug, required this.size, required this.fallback});

  final String slug;
  final double size;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F4EF),
        borderRadius: BorderRadius.circular(Radii.chip),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.chip - 5),
        child: Image.asset(
          'assets/media/e3d_thumbs/$slug.webp',
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => DemoDb.hasDemo(slug) ? DemoThumb(slug: slug, size: size) : fallback,
        ),
      ),
    );
  }
}
