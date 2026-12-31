import 'e3d_map.dart';

/// The library the app shows: only the exercises that have a live 3D clip.
///
/// The rest of the catalogue stays in `assets/seed/exercises.json` (and in the
/// repo) for reference, but it is not browsable: an exercise without its own
/// 3D clip is no longer offered.
bool inLibrary(String slug) => kE3dExerciseIds.containsKey(slug);
