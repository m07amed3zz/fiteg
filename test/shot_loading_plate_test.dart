// Captures the loading mark on its own, in the app's theme: the hero plate and
// the thumbnail tiles. This is the state the exercise screen shows for the
// moment before a 3D model is on screen.
//
//   flutter test test/shot_loading_plate_test.dart --update-goldens
import 'dart:io';

import 'package:fiteg/core/motion_flag.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/exercises/e3d_skeleton.dart';
import 'package:flutter/services.dart' show ByteData, FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _fonts() async {
  final arabic = FontLoader('NotoSansArabic');
  for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    arabic.addFont(Future.value(ByteData.view(File('assets/fonts/NotoSansArabic-$n.ttf').readAsBytesSync().buffer)));
  }
  await arabic.load();
  // The plates carry the Lucide figure; without the font the shot shows a box.
  for (final w in <int>[100, 200, 300, 400, 500, 600]) {
    final lucide = FontLoader('packages/lucide_icons_flutter/Lucide$w');
    lucide.addFont(rootBundle.load('packages/lucide_icons_flutter/assets/build_font/LucideVariable-w$w.ttf'));
    await lucide.load();
  }
  final lucideBase = FontLoader('packages/lucide_icons_flutter/Lucide');
  lucideBase.addFont(rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'));
  await lucideBase.load();
  final material = FontLoader('MaterialIcons');
  material.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await material.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    MotionFlag.freeze = true;
    await _fonts();
  });
  tearDownAll(() => MotionFlag.freeze = false);

  testWidgets('loading_plate', (tester) async {
    tester.view.physicalSize = const Size(1080, 1500);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: const ColoredBox(
        color: Color(0xFF0B0A08),
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(22)),
                child: AspectRatio(aspectRatio: 1.15, child: E3dSkeleton(still: true)),
              ),
              SizedBox(height: 24),
              Row(
                children: [
                  E3dSkeletonTile(size: 62, radius: 14),
                  SizedBox(width: 16),
                  E3dPlaceholderTile(size: 62, radius: 14),
                  SizedBox(width: 16),
                  E3dSkeletonTile(size: 44, radius: 8),
                  SizedBox(width: 16),
                  E3dPlaceholderTile(size: 44, radius: 8),
                ],
              ),
            ],
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 16));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/loading_plate.png'));
  });
}
