// Renders the three movement-phase pictures for every exercise that has a 3D
// clip, straight out of that same clip, so the phase cards on the detail
// screen show the same model and the same camera as the hero player.
//
// The clip header carries the phase start frames (`steps`), so each picture is
// the real pose at the start of that phase, not an arbitrary frame.
//
//   flutter test test/e3d_frames_test.dart
//
// Also writes the frames of the row's still into build/thumb_frames/<slug>/;
// tools/make_thumbs.py picks one frame from each for assets/media/e3d_stills.
//
// Writes assets/media/e3d_frames/<slug>_1.png .. _3.png, which make_thumbs.py
// turns into .webp: the bundle carries pictures, never a video.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:exercise_player_3d/exercise_player_3d.dart';
import 'package:fiteg/features/exercises/e3d_map.dart';
import 'package:fiteg/features/exercises/e3d_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('render the 3D phase frames', (tester) async {
    final dir = Directory('assets/media/e3d_frames');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    // One loop of the movement, in this many pictures.
    const thumbFrames = 16;

    final source = AssetExerciseDataSource(prefix: 'assets/e3d');
    final renderer = ExerciseThumbnailRenderer(dataSource: source, maxConcurrent: 4);
    var written = 0;
    var skipped = 0;
    final failures = <String>[];

    await tester.runAsync(() async {
      for (final entry in kE3dExerciseIds.entries) {
        final slug = entry.key;
        final id = entry.value;
        final targets = [for (var i = 1; i <= 3; i++) File('${dir.path}/${slug}_$i.png')];
        final loopDir = Directory('build/thumb_frames/$slug');
        final done = File('${loopDir.path}/duration_ms.txt');
        if (targets.every((f) => f.existsSync() && f.lengthSync() > 2000) && done.existsSync()) {
          skipped++;
          continue;
        }
        try {
          final clip = await source.loadClip(id, ExerciseSex.male);
          final frames = clip.header.steps.map((s) => s.isEmpty ? 0 : s.first).toList();
          final last = clip.frameCount - 1;
          final picks = <int>[
            if (frames.isNotEmpty) frames[0] else 0,
            if (frames.length > 1) frames[1] else (last ~/ 2),
            if (frames.length > 2) frames[2] else last,
          ];
          for (var i = 0; i < 3; i++) {
            final frame = picks[i].clamp(0, last < 0 ? 0 : last);
            final Uint8List bytes = await renderer.renderThumbnail(
              exerciseId: id,
              sex: ExerciseSex.male,
              size: const Size(420, 420),
              frame: frame,
              theme: kE3dTheme,
              accent: kE3dAccent,
            );
            targets[i].writeAsBytesSync(bytes);
          }
          // The moving thumbnail: evenly spaced frames over the whole clip,
          // which is one full repetition.
          loopDir.createSync(recursive: true);
          for (var i = 0; i < thumbFrames; i++) {
            final Uint8List bytes = await renderer.renderThumbnail(
              exerciseId: id,
              sex: ExerciseSex.male,
              size: const Size(200, 200),
              frame: (clip.frameCount * i) ~/ thumbFrames,
              theme: kE3dTheme,
              accent: kE3dAccent,
            );
            File('${loopDir.path}/${i.toString().padLeft(2, '0')}.png').writeAsBytesSync(bytes);
          }
          // Written last, so a half-rendered loop is rendered again.
          done.writeAsStringSync('${(clip.frameCount / clip.header.fps * 1000 / thumbFrames).round()}');
          written++;
        } catch (e) {
          failures.add('$slug: $e');
        }
      }
    });

    renderer.dispose();
    // ignore: avoid_print
    print('e3d frames: $written rendered, $skipped already there, ${failures.length} failed');
    for (final f in failures.take(10)) {
      // ignore: avoid_print
      print('FAIL $f');
    }
    expect(written + skipped, greaterThan(0));
    // A clip that cannot be loaded or rendered is a missing model on a real
    // row: the run goes red instead of carrying the count.
    expect(failures, isEmpty, reason: failures.take(10).join('; '));
  }, timeout: const Timeout(Duration(minutes: 45)));
}
