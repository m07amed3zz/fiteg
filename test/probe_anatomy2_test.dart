import 'dart:io';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/exercises/anatomy_map.dart';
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

  testWidgets('anatomy map layers', (tester) async {
    tester.view.physicalSize = const Size(1000, 1000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: Scaffold(
        backgroundColor: const Color(0xFF141519),
        body: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(children: const [
            Expanded(child: AnatomyMap(primary: 'chest', secondary: ['triceps', 'shoulders_front'], height: 230)),
          ]),
        ),
      ),
    ));
    await tester.runAsync(() async {
      for (final e in tester.elementList(find.byType(Image))) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/anatomy2.png'));
  });
}
