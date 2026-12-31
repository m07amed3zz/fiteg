import 'package:material_ui/material_ui.dart';

class Insets {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double page = 20;
}

class Radii {
  static const double card = 26;
  static const double field = 18;
  static const double chip = 14;
  static const double pill = 999;
}

class Motion {
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration base = Duration(milliseconds: 260);
  static const Duration slow = Duration(milliseconds: 420);
  static const Curve curve = Curves.easeOutCubic;
}

/// Warm, charcoal-first identity: cream text on near-black, amber accent,
/// soft glow instead of hard shadows.
class Brand {
  static const Color amber = Color(0xFFFFA53D);
  static const Color amberDeep = Color(0xFFE9703C);
  static const Color cream = Color(0xFFF3ECE2);
  static const Color charcoal = Color(0xFF0B0B0D);
  static const Color card = Color(0xFF17181C);
  static const Color cardRaised = Color(0xFF1E2025);
  static const Color line = Color(0xFF2A2C32);
  static const Color muted = Color(0xFFA29C93);

  /// Ink for text and icons sitting on the amber fill. The amber gradient is
  /// bright in both themes, so its content is always dark: white on it measures
  /// 1.85:1, this measures 7:1.
  static const Color ink = Color(0xFF1A1208);
  static const Color inkSoft = Color(0xFF4A3315);
  static const Color sage = Color(0xFF8FD0B0);

  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFF2A1E12), Color(0xFF14100D)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient amberGradient = LinearGradient(
    colors: [Color(0xFFFFC06A), Color(0xFFF0812E)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient creamGradient = LinearGradient(
    colors: [Color(0xFFFFF6EC), Color(0xFFF6E9DA)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );
}

class Shadows {
  // Light cards sit on a warm grey field, so they carry a real shadow and a
  // hairline instead of the near-invisible one the inverted dark theme had.
  static List<BoxShadow> card(Brightness b) => b == Brightness.dark
      ? const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 10), spreadRadius: -8)]
      : const [
          BoxShadow(color: Color(0x1F3A2A16), blurRadius: 18, offset: Offset(0, 6), spreadRadius: -4),
          BoxShadow(color: Color(0x0F3A2A16), blurRadius: 2, offset: Offset(0, 1), spreadRadius: 0),
        ];

  static List<BoxShadow> glow(Brightness b) => b == Brightness.dark
      ? const [BoxShadow(color: Color(0x33FFA53D), blurRadius: 34, offset: Offset(0, 12), spreadRadius: -10)]
      : const [BoxShadow(color: Color(0x2EFFA53D), blurRadius: 26, offset: Offset(0, 10), spreadRadius: -8)];
}
