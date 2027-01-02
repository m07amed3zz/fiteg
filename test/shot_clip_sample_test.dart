// Renders one exercise's whole 3D clip as a run of pictures, so a sample video
// of a single clip can be stitched for review.
//
//   flutter test test/shot_clip_sample_test.dart
//
// Writes test/shots/clip/f_000.png .. f_039.png at 540x540, one full
// repetition, evenly spaced over the clip's frames.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:exercise_player_3d/exercise_player_3d.dart';
import 'package:fiteg/features/exercises/e3d_map.dart';
import 'package:fiteg/features/exercises/e3d_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('render one clip as a run of pictures', (tester) async {
    // The barbell bench press: the movement everyone recognises, so the sample
    // shows what a clip is without needing the movement explained.
    const slug = 'barbell_bench_press';
    const frameCount = 40;
    const side = 540.0;

    final id = kE3dExerciseIds[slug];
    expect(id, isNotNull, reason: 'no 3D clip is mapped for $slug');

    final dir = Directory('test/shots/clip');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);

    final source = AssetExerciseDataSource(prefix: 'assets/e3d');
    final renderer = ExerciseThumbnailRenderer(dataSource: source, maxConcurrent: 1);
    var written = 0;

    await tester.runAsync(() async {
      final clip = await source.loadClip(id!, ExerciseSex.male);
      expect(clip.frameCount, greaterThan(1), reason: 'the clip carries no movement');
      for (var i = 0; i < frameCount; i++) {
        final Uint8List bytes = await renderer.renderThumbnail(
          exerciseId: id,
          sex: ExerciseSex.male,
          size: const Size(side, side),
          frame: (clip.frameCount * i) ~/ frameCount,
          theme: kE3dTheme,
          accent: kE3dAccent,
        );
        File('${dir.path}/f_${i.toString().padLeft(3, '0')}.png').writeAsBytesSync(bytes);
        if (bytes.length > 2000) written++;
      }
      // ignore: avoid_print
      print('clip sample: $written of $frameCount frames written from a '
          '${clip.frameCount}-frame clip at ${clip.header.fps} fps');
    });

    renderer.dispose();
    expect(written, frameCount);
  }, timeout: const Timeout(Duration(minutes: 20)));
}
