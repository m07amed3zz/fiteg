import 'package:flutter_datetime_picker_plus/flutter_datetime_picker_plus.dart' as wheel;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('picker import', (tester) async {
    print('P1');
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('hi'))));
    print('P2');
    expect(wheel.LocaleType.ar, isNotNull);
    print('P3');
  });
}
