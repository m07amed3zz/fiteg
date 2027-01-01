// A library card carries the program's photos and flips between them with an
// arrow on each side.
//
// The photos the user is sending are not in the bundle yet, so these shots use
// the cover artwork that is already there as stand-ins: they prove the slide,
// the arrows and the single-photo case, not the final art.
import 'package:fiteg/features/programs/program_photo_slider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget card(List<String> photos) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(),
        home: Scaffold(
          backgroundColor: const Color(0xFF0B0A08),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: ProgramPhotoSlider(photos: photos, arabic: true),
                ),
              ),
            ),
          ),
        ),
      );

  testWidgets('the card flips between photos and hides the arrows for one', (tester) async {
    tester.view.physicalSize = const Size(1080, 760);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    const photos = [
      'assets/covers/ppl_ar.webp',
      'assets/covers/arnold_ar.webp',
      'assets/covers/bro_ar.webp',
    ];
    await tester.pumpWidget(card(photos));
    await tester.runAsync(() async {
      for (final p in photos) {
        await precacheImage(AssetImage(p), tester.element(find.byType(Scaffold)));
      }
    });
    await tester.pump();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/program_slider_1.png'));

    // Mid-move both photos are on the card: the old one leaving, the new one
    // sliding in from the arrow that was pressed.
    await tester.tap(find.byIcon(LucideIcons.chevronRight));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.byType(Image), findsNWidgets(2), reason: 'the move is a slide between two photos');
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/program_slider_2.png'));
    expect(find.byIcon(LucideIcons.chevronLeft), findsOneWidget, reason: 'the arrow on the other side stays');
    expect(find.byIcon(LucideIcons.chevronRight), findsOneWidget);

    // A single photo is just a photo: no arrows over it.
    await tester.pumpWidget(card(const ['assets/covers/ppl_ar.webp']));
    await tester.pump();
    expect(find.byIcon(LucideIcons.chevronLeft), findsNothing);
    expect(find.byIcon(LucideIcons.chevronRight), findsNothing);
  });
}
