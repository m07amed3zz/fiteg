// Renders one loop of every exercise in the dataset catalog, for the picking
// page the owner keeps: a still per row and a short animation the row plays
// when he taps it.
//
// The catalog is written by the workflow to build/catalog.json; the clips are
// the ones the same workflow fetched into assets/e3d. Nothing here is part of
// the app.
//
//   flutter test test/catalog_frames_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:exercise_player_3d/exercise_player_3d.dart';
import 'package:fiteg/features/exercises/e3d_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('render the catalog frames', (tester) async {
    const frames = 16;
    final catalog = jsonDecode(File('build/catalog.json').readAsStringSync()) as List<dynamic>;
    final ids = [for (final e in catalog) (e as Map<String, dynamic>)['id'] as String];
    final out = Directory('build/catalog_frames');
    out.createSync(recursive: true);

    final source = AssetExerciseDataSource(prefix: 'assets/e3d');
    final renderer = ExerciseThumbnailRenderer(dataSource: source, maxConcurrent: 4);
    var written = 0;
    var skipped = 0;
    final failures = <String>[];

    await tester.runAsync(() async {
      for (final id in ids) {
        final loopDir = Directory('${out.path}/$id');
        final done = File('${loopDir.path}/duration_ms.txt');
        if (done.existsSync() && loopDir.listSync().whereType<File>().where((f) => f.path.endsWith('.png')).length >= frames) {
          skipped++;
          continue;
        }
        try {
          final clip = await source.loadClip(id, ExerciseSex.male);
          loopDir.createSync(recursive: true);
          for (var i = 0; i < frames; i++) {
            final Uint8List bytes = await renderer.renderThumbnail(
              exerciseId: id,
              sex: ExerciseSex.male,
              size: const Size(220, 220),
              frame: (clip.frameCount * i) ~/ frames,
              theme: kE3dTheme,
              accent: kE3dAccent,
            );
            File('${loopDir.path}/${i.toString().padLeft(2, '0')}.png').writeAsBytesSync(bytes);
          }
          done.writeAsStringSync('${(clip.frameCount / clip.header.fps * 1000 / frames).round()}');
          written++;
          if (written % 20 == 0) {
            // ignore: avoid_print
            print('catalog frames: $written rendered');
          }
        } catch (e) {
          failures.add('$id: $e');
        }
      }
    });

    renderer.dispose();
    // ignore: avoid_print
    print('catalog frames: $written rendered, $skipped already there, ${failures.length} failed');
    for (final f in failures.take(20)) {
      // ignore: avoid_print
      print('FAIL $f');
    }
    expect(written + skipped, greaterThan(0));
  }, timeout: const Timeout(Duration(minutes: 120)));
}
