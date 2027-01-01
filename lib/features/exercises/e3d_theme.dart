import 'package:exercise_player_3d/exercise_player_3d.dart' hide Exercise;
import 'package:material_ui/material_ui.dart';

/// The studio the 3D model stands in.
///
/// The player paints its own backdrop, so a light theme put a white card in the
/// middle of a dark screen. These are FitEG's own dark tones, with the warm rim
/// the app uses for light, so the model reads as part of the page.
const ExerciseTheme kE3dTheme = ExerciseTheme(
  halo: Color(0xFF2B2621),
  middle: Color(0xFF17161A),
  edge: Color(0xFF0B0A08),
  rimLight: Color(0xFFFFB27A),
);

/// The colour the player paints the worked muscles with.
const Color kE3dAccent = Color(0xFFFF7A1A);
