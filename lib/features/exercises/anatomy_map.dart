import 'package:material_ui/material_ui.dart';

/// The real anatomical map: a front and a rear body drawn muscle by muscle
/// (Open-Muscle-Map, MIT). Each muscle is its own transparent layer, so the
/// targeted ones are tinted orange and turquoise exactly where they sit.
///
/// `assets/muscle_map/manifest.json` is generated with the layers by
/// `tools/build_anatomy_map.py`.
class AnatomyMap extends StatelessWidget {
  const AnatomyMap({
    super.key,
    required this.primary,
    this.secondary = const [],
    this.height = 250,
    this.primaryColor = const Color(0xFFFF7A1A),
    this.secondaryColor = const Color(0xFF26C6DA),
  });

  final String primary;
  final List<String> secondary;
  final double height;
  final Color primaryColor;
  final Color secondaryColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pri = kAnatomyLayers[primary] ?? const [];
    final sec = {for (final s in secondary) ...?kAnatomyLayers[s]};
    // The artwork is a light drawing. In the dark theme it is re-toned onto the
    // screen's own ground (see _View) so the section reads as part of the page
    // instead of a white card; in the light theme it keeps its cream plate.
    final dark = scheme.brightness == Brightness.dark;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF101116) : const Color(0xFFF7F5F1),
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final view in const ['front', 'rear'])
            Expanded(child: _View(view: view, primary: pri, secondary: sec, primaryColor: primaryColor, secondaryColor: secondaryColor, scheme: scheme)),
        ],
      ),
    );
  }
}

class _View extends StatelessWidget {
  const _View({
    required this.view,
    required this.primary,
    required this.secondary,
    required this.primaryColor,
    required this.secondaryColor,
    required this.scheme,
  });

  final String view;
  final List<(String, String)> primary;
  final Set<(String, String)> secondary;
  final Color primaryColor;
  final Color secondaryColor;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final layers = [
      for (final (v, id) in secondary)
        if (v == view) (id, secondaryColor),
      for (final (v, id) in primary)
        if (v == view) (id, primaryColor),
    ];
    final dark = scheme.brightness == Brightness.dark;
    final base = 'assets/muscle_map/${view}_base.png';
    return Stack(
      fit: StackFit.expand,
      children: [
        if (!dark)
          Image.asset(base, fit: BoxFit.contain)
        else ...[
          // The drawing turned into a dark figure: a flat silhouette in the
          // screen's grey, then the artwork's own shading over it so the body
          // keeps its shape instead of reading as a cut-out.
          ColorFiltered(
            colorFilter: const ColorFilter.mode(Color(0xFF40404A), BlendMode.srcIn),
            child: Image.asset(base, fit: BoxFit.contain),
          ),
          Opacity(opacity: 0.20, child: Image.asset(base, fit: BoxFit.contain)),
        ],
        for (final (id, colour) in layers)
          ColorFiltered(
            colorFilter: ColorFilter.mode(colour, BlendMode.srcIn),
            child: Image.asset('assets/muscle_map/${view}_$id.png', fit: BoxFit.contain),
          ),
      ],
    );
  }
}

/// Our muscle code -> the map's own layers, as (view, muscle id).
const Map<String, List<(String, String)>> kAnatomyLayers = {
  'chest': [('front', 'pectoralis_major')],
  'shoulders_front': [('front', 'anterior_deltoid')],
  'shoulders_side': [('front', 'lateral_deltoid')],
  'shoulders_rear': [('rear', 'posterior_deltoid')],
  'biceps': [('front', 'biceps_brachii'), ('front', 'brachialis')],
  'triceps': [('rear', 'triceps_brachii')],
  'forearms': [('front', 'forearm_flexors'), ('rear', 'forearm_extensors')],
  'abs': [('front', 'rectus_abdominis')],
  'obliques': [('front', 'external_oblique'), ('rear', 'external_oblique')],
  'lats': [('rear', 'latissimus_dorsi')],
  'upper_back': [('rear', 'trapezius')],
  'traps': [('rear', 'trapezius')],
  'lower_back': [('rear', 'erector_spinae')],
  'glutes': [('rear', 'gluteus_maximus')],
  'quads': [('front', 'rectus_femoris'), ('front', 'vastus_lateralis'), ('front', 'vastus_medialis')],
  'hamstrings': [('rear', 'biceps_femoris'), ('rear', 'medial_hamstrings')],
  'calves': [('front', 'gastrocnemius'), ('rear', 'gastrocnemius'), ('rear', 'soleus')],
  'adductors': [('front', 'hip_adductors')],
  'abductors': [('rear', 'gluteus_medius')],
};
