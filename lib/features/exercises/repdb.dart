import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import 'anim3d.dart';

/// Clips from the free RepDB pack (CC BY-NC 4.0), mapped onto our exercises.
///
/// The pack covers 30 movements; the rest of the catalogue has no clip and the
/// detail screen shows the muscle map and the phases instead.
class RepDb {
  RepDb._();
  static Map<String, String>? _clips;

  static Future<void> load() async {
    try {
      final raw = await rootBundle.loadString('assets/repdb/map.json');
      final data = json.decode(raw) as Map<String, Object?>;
      _clips = (data['clips'] as Map<String, Object?>).map((k, v) => MapEntry(k, v as String));
    } catch (_) {
      _clips = const {};
    }
  }

  /// Asset path for this exercise's clip, or null when the pack has none.
  ///
  /// The CC0 3D pack (assets/media/edb/<slug>.mp4) wins when it covers the
  /// exercise; otherwise the RepDB clip is used.
  static String? clipFor(String slug) {
    // The webmate mp4 pack is gone: exercises that had it now render live 3D
    // (see e3d_map.dart) and keep the webp frame as their poster.
    final id = _clips?[slug];
    return id == null ? null : 'assets/repdb/clips/$id.mp4';
  }

  /// First frame of the clip, used as the card's poster.
  static String? posterFor(String slug) {
    if (kAnim3dSlugs.contains(slug)) return 'assets/media/edb/$slug.webp';
    final id = _clips?[slug];
    return id == null ? null : 'assets/repdb/posters/$id.webp';
  }

  static const String credit = '3D clips — CC0 · RepDB — CC BY-NC 4.0';

  static Set<String>? _layerFiles;

  /// Which overlay files the pack actually ships.
  static Future<void> loadLayers() async {
    try {
      final raw = await rootBundle.loadString('assets/repdb/muscle_map/manifest.json');
      final data = json.decode(raw) as Map<String, Object?>;
      final front = data['front'] as Map<String, Object?>;
      _layerFiles = {
        for (final m in (front['muscles'] as List<Object?>).cast<Map<String, Object?>>())
          (m['file'] as String).replaceAll('.webp', ''),
      };
    } catch (_) {
      _layerFiles = const {};
    }
  }

  /// Our muscle code -> the pack's layer name.
  static const Map<String, String> layers = {
    'chest': 'pectoralis_major',
    'shoulders_front': 'deltoids',
    'biceps': 'biceps_brachii',
    'abs': 'abdominals',
    'quads': 'rectus_femoris',
  };

  static bool hasLayerFor(String muscleCode) => layers.containsKey(muscleCode);

  static bool anyUntinted(List<String> codes) => codes.any((c) => !layers.containsKey(c));

  static bool _hasLayer(String name) => _layerFiles == null || (_layerFiles?.contains(name) ?? false);

  static Future<void>? _pending;

  /// Loads the mapping and the layer list once, from anywhere.
  ///
  /// A failed load must not poison the cache: the future is cleared so the next
  /// caller retries instead of inheriting the same failure forever.
  static Future<void> ensureLoaded() {
    final pending = _pending;
    if (pending != null) return pending;
    final future = _loadAll();
    _pending = future;
    return future.catchError((Object e, StackTrace st) {
      if (identical(_pending, future)) _pending = null;
      throw e;
    });
  }

  static Future<void> _loadAll() async {
    await load();
    await loadLayers();
  }
}

/// The pack's own muscle art: a front body plus one overlay per muscle.
/// The free pack has no back view, so the front is all we show rather than
/// inventing a posterior figure.
class RepDbMuscleMap extends StatelessWidget {
  const RepDbMuscleMap({
    super.key,
    required this.primary,
    this.secondary = const [],
    this.primaryColor = const Color(0xFFFF7A1A),
    this.secondaryColor = const Color(0xFF26C6DA),
    this.height = 260,
  });

  final String primary;
  final List<String> secondary;
  final Color primaryColor;
  final Color secondaryColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final painted = <(String, Color)>[
      for (final code in secondary)
        if (RepDb.layers[code] != null) (RepDb.layers[code]!, secondaryColor),
      if (RepDb.layers[primary] != null) (RepDb.layers[primary]!, primaryColor),
    ];
    return SizedBox(
      height: height,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 1510,
          height: 4064,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset('assets/repdb/muscle_map/front_base.webp', fit: BoxFit.fill),
              for (final (layer, color) in painted)
                for (final side in ['L', 'R'])
                  if (RepDb._hasLayer('front_${layer}_$side'))
                    ColorFiltered(
                      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                      child: Image.asset(
                        'assets/repdb/muscle_map/front_${layer}_$side.webp',
                        fit: BoxFit.fill,
                      ),
                    ),
              // Keep the base readable in dark mode without washing it out.
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.surface.withValues(alpha: scheme.brightness == Brightness.dark ? 0.0 : 0.0),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The muscle map cropped to the muscle it trains, for a list thumbnail.
///
/// A whole body shrunk to 50 px reads as a grey mannequin; the point of the
/// thumbnail is the highlighted muscle, so the figure is drawn three times the
/// tile and the tile looks at the band that carries that muscle.
class MuscleThumb extends StatelessWidget {
  const MuscleThumb({super.key, required this.muscle, this.size = 54});

  final String muscle;
  final double size;

  Alignment get _focus => switch (muscle) {
        'chest' || 'shoulders_front' || 'shoulders_side' || 'shoulders_rear' || 'traps' || 'biceps' || 'triceps' => const Alignment(0, -0.62),
        'abs' || 'obliques' || 'lower_back' => const Alignment(0, -0.18),
        'lats' || 'upper_back' => const Alignment(0, -0.35),
        'quads' || 'hamstrings' || 'glutes' || 'adductors' || 'abductors' => const Alignment(0, 0.5),
        'calves' => const Alignment(0, 0.88),
        _ => Alignment.center,
      };

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: OverflowBox(
          maxHeight: size * 3,
          minHeight: size * 3,
          alignment: _focus,
          child: RepDbMuscleMap(primary: muscle, secondary: const [], height: size * 3),
        ),
      ),
    );
  }
}
