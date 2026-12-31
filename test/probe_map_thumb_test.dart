import 'dart:io';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/exercises/repdb.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _fonts() async {
  final arabic = FontLoader('NotoSansArabic');
  for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    arabic.addFont(Future.value(ByteData.view(File('assets/fonts/NotoSansArabic-$n.ttf').readAsBytesSync().buffer)));
  }
  await arabic.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  testWidgets('muscle map thumbnails', (tester) async {
    tester.view.physicalSize = const Size(1080, 700);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: Scaffold(
        backgroundColor: const Color(0xFF141519),
        body: Center(
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (final m in ['chest', 'abs', 'quads'])
              Container(
                width: 96,
                height: 96,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F4EF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: MuscleThumb(muscle: m, size: 56),
              ),
          ]),
        ),
      ),
    ));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await tester.pump();
    }
    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/map_thumbs.png'));
  });
}
