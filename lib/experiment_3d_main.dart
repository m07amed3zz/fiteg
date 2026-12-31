// Isolated experiment: renders one exercise with the `exercise_player_3d`
// package (pub.dev 0.4.0, MIT) instead of the bundled video / GIF clips.
//
// This file is NOT wired into the app. Build it on its own:
//   flutter build apk --release -t lib/experiment_3d_main.dart \
//     --target-platform android-arm64
// The dataset is fetched in CI with:
//   dart run exercise_player_3d:dataset fetch --exercises barbell-bench-press \
//     --out assets/exercises
import 'package:exercise_player_3d/exercise_player_3d.dart';
import 'package:flutter/material.dart';

/// Exercise id inside the TTF1 dataset.
const String kExperimentExercise = 'barbell-bench-press';

void main() {
  runApp(const Experiment3dApp());
}

class Experiment3dApp extends StatelessWidget {
  const Experiment3dApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Exercise Player 3D - تجربة',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF2F6FED),
      ),
      home: const Experiment3dScreen(),
    );
  }
}

class Experiment3dScreen extends StatefulWidget {
  const Experiment3dScreen({super.key});

  @override
  State<Experiment3dScreen> createState() => _Experiment3dScreenState();
}

class _Experiment3dScreenState extends State<Experiment3dScreen> {
  final AssetExerciseDataSource _data = AssetExerciseDataSource(
    prefix: 'assets/exercises',
  );
  bool _playing = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('تجربة 3D - exercise_player_3d'),
        centerTitle: true,
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: ExercisePlayer3D(
              dataSource: _data,
              exerciseId: kExperimentExercise,
              playing: _playing,
              theme: ExerciseTheme.softBlue,
              accent: const Color(0xFF2F6FED),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: const <Widget>[
                        Text(
                          'Barbell Bench Press',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'رسم 3D لحظي من الحزمة - مش فيديو',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    onPressed: () => setState(() => _playing = !_playing),
                    icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
