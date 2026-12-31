import 'dart:io';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/core/theme/tokens.dart';
import 'package:fiteg/features/exercises/muscle_map.dart';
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

  testWidgets('anatomy map', (tester) async {
    tester.view.physicalSize = const Size(1000, 1500);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: Scaffold(
        backgroundColor: const Color(0xFF141519),
        body: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            for (final pair in [
              ('chest', ['triceps', 'shoulders_front']),
              ('glutes', ['hamstrings']),
              ('hamstrings', ['glutes']),
            ])
              Expanded(
                child: MiniMuscleMap(
                  primary: pair.$1,
                  secondary: pair.$2,
                  primaryColor: Brand.amber,
                  secondaryColor: const Color(0xFF26C6DA),
                  height: 190,
                ),
              ),
          ]),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/anatomy.png'));
  });
}
