import 'package:exercise_player_3d/exercise_player_3d.dart' hide Exercise;

/// The one data source every player in the app reads: the 3D clips, rigs and
/// skins that ship in the bundle under `assets/e3d`.
///
/// The exercise screen is the only place that plays a clip. Everywhere else an
/// exercise appears as one still of the same model, so nothing in the app
/// carries a rendered video.
final AssetExerciseDataSource e3dSource = AssetExerciseDataSource(prefix: 'assets/e3d');
