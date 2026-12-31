// Renders the three movement-phase pictures for every exercise that has a 3D
// clip, straight out of that same clip, so the phase cards on the detail
// screen show the same model and the same camera as the hero player.
//
// The clip header carries the phase start frames (`steps`), so each picture is
// the real pose at the start of that phase, not an arbitrary frame.
//
//   flutter test test/e3d_frames_test.dart
//
// Also writes the library thumbnail: assets/media/e3d_thumbs/<slug>.png,
// taken at the frame where the movement is deepest, so the list, the hero and
// the phase cards are all the same model.
//
// Writes assets/media/e3d_frames/<slug>_1.png .. _3.png
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:exercise_player_3d/exercise_player_3d.dart';
import 'package:fiteg/features/exercises/e3d_map.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('render the 3D phase frames', (tester) async {
    final dir = Directory('assets/media/e3d_frames');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final thumbDir = Directory('assets/media/e3d_thumbs');
    if (!thumbDir.existsSync()) thumbDir.createSync(recursive: true);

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
        final thumb = File('${thumbDir.path}/$slug.png');
        final webps = [
          for (var i = 1; i <= 3; i++) File('${dir.path}/${slug}_$i.webp'),
          File('${thumbDir.path}/$slug.webp'),
        ];
        if (webps.every((f) => f.existsSync() && f.lengthSync() > 800) ||
            (targets.every((f) => f.existsSync() && f.lengthSync() > 2000) &&
                thumb.existsSync() &&
                thumb.lengthSync() > 2000)) {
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
              size: const Size(320, 320),
              frame: frame,
              theme: ExerciseTheme.softBlue,
            );
            targets[i].writeAsBytesSync(bytes);
          }
          // The library thumbnail: the deepest frame of the clip.
          var peak = 0;
          final depth = clip.depth;
          for (var f = 0; f < depth.length; f++) {
            if (depth[f] > depth[peak]) peak = f;
          }
          final Uint8List thumbBytes = await renderer.renderThumbnail(
            exerciseId: id,
            sex: ExerciseSex.male,
            size: const Size(320, 320),
            frame: peak,
            theme: ExerciseTheme.softBlue,
          );
          thumb.writeAsBytesSync(thumbBytes);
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
  }, timeout: const Timeout(Duration(minutes: 25)));
}
