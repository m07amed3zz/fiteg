import 'dart:io';
import 'package:fiteg/core/db/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  testWidgets('no db', (tester) async {
    print('A');
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('hi'))));
    print('B');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    print('C');
  });
  testWidgets('with db', (tester) async {
    print('D');
    late AppDatabase db;
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('t');
      db = await AppDatabase.openWith(databaseFactoryFfi, path: '${dir.path}/t.db');
    });
    print('E');
    expect(db, isNotNull);
  });
}
