// Every library card as the app draws it: the user's own artwork, Arabic
// first, with the arrows that flip it to the English card.
//
// The shots are the preview the user sees before the change ships, so they are
// drawn from the real assets the app bundles, not from copies.
import 'dart:io';

import 'package:fiteg/features/programs/program_photo_slider.dart';
import 'package:fiteg/features/programs/program_photos.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// The arrows are Lucide glyphs; without their font they come out as empty
/// boxes in the capture even though the app itself ships the font.
Future<void> _fonts() async {
  final lucide = File('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev/lucide_icons_flutter-4.0.5/assets/lucide.ttf');
  if (lucide.existsSync()) {
    final loader = FontLoader('packages/lucide_icons_flutter/Lucide');
    loader.addFont(Future.value(ByteData.view(lucide.readAsBytesSync().buffer)));
    await loader.load();
  }
}

Widget _card(String id) => ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: kProgramCardAspect,
        child: ProgramPhotoSlider(photos: programPhotos(id), arabic: true),
      ),
    );

Widget _grid(List<String> ids) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: Scaffold(
        backgroundColor: const Color(0xFF0B0A08),
        body: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Rows of three, as many rows as this page actually holds: the
                // last page carries three cards, not six.
                for (var row = 0; row * 3 < ids.length; row++)
                  Row(
                    children: [
                      for (var col = 0; col < 3; col++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: row * 3 + col < ids.length
                                ? _card(ids[row * 3 + col])
                                : const SizedBox.shrink(),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );

Widget _single(String id) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: Scaffold(
        backgroundColor: const Color(0xFF0B0A08),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: _card(id),
          ),
        ),
      ),
    );

Future<void> _precache(WidgetTester tester, List<String> ids) async {
  await tester.runAsync(() async {
    final element = tester.element(find.byType(Scaffold));
    for (final id in ids) {
      for (final p in programPhotos(id)) {
        await precacheImage(AssetImage(p), element);
      }
    }
  });
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  // Every card in the library, six to a picture. The three home programs sit
  // past the twelfth, so a fixed take/skip would never show them.
  for (var page = 0; page * 6 < kLibraryProgramIds.length; page++) {
    final first = page * 6;
    final ids = kLibraryProgramIds.skip(first).take(6).toList();
    testWidgets('the library cards, page ${page + 1}', (tester) async {
      tester.view.physicalSize = const Size(1080, 960);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_grid(ids));
      await _precache(tester, ids);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/program_cards_${page + 1}.png'));
    });
  }

  testWidgets('one card flips to its English artwork', (tester) async {
    tester.view.physicalSize = const Size(1080, 960);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    const id = 'prog_wendler';
    await tester.pumpWidget(_single(id));
    await _precache(tester, const [id]);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/program_card_ar.png'));

    await tester.tap(find.byIcon(LucideIcons.chevronRight));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/program_card_en.png'));
  });
}
