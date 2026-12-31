import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _amber = Color(0xFFE8933A);

const _arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
String _ar(String s) {
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final d = ch.codeUnitAt(0) - 48;
    b.write(d >= 0 && d <= 9 ? _arabicDigits[d] : ch);
  }
  return b.toString();
}

TextStyle _t(double size, double w, {Color color = Colors.white, double? ls}) => TextStyle(
      fontFamily: 'Cairo',
      fontSize: size,
      height: 1.2,
      letterSpacing: ls,
      color: color,
      fontVariations: [FontVariation('wght', w)],
    );

class Cover extends StatelessWidget {
  const Cover({
    super.key,
    required this.index,
    required this.total,
    required this.title,
    required this.tagline,
    required this.meta,
    required this.days,
    required this.rtl,
    required this.sweep,
  });
  final int index, total;
  final String title, tagline, meta;
  final List<String> days;
  final bool rtl;
  final double sweep;

  @override
  Widget build(BuildContext context) {
    final dir = rtl ? TextDirection.rtl : TextDirection.ltr;
    return SizedBox(
      width: 1080,
      height: 1350,
      child: Stack(children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Color(0xFF111113), Color(0xFF08080A), Color(0xFF161009)],
                stops: [0.0, 0.55, 1.0],
              ),
            ),
          ),
        ),
        Positioned(
          left: -220, top: -180,
          child: Container(
            width: 900, height: 900,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [_amber.withValues(alpha: 0.30), _amber.withValues(alpha: 0.0)]),
            ),
          ),
        ),
        Positioned.fill(child: CustomPaint(painter: _Rings(sweep))),
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(72, 84, 72, 300),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  decoration: BoxDecoration(
                    border: Border.all(color: _amber.withValues(alpha: 0.55)),
                    borderRadius: BorderRadius.circular(40),
                  ),
                  child: Text('FitEG', style: _t(26, 700, color: _amber, ls: 3)),
                ),
                Text(rtl
                        ? _ar('${index.toString().padLeft(2, '0')} / ${total.toString().padLeft(2, '0')}')
                        : '${index.toString().padLeft(2, '0')} / ${total.toString().padLeft(2, '0')}',
                    textDirection: TextDirection.ltr,
                    style: _t(26, 600, color: Colors.white38, ls: 2)),
              ]),
              const Spacer(),
              Center(
                child: Container(
                  width: 720, height: 720,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: _amber.withValues(alpha: 0.75), width: 2),
                    color: const Color(0xFF100D09),
                    boxShadow: [BoxShadow(color: _amber.withValues(alpha: 0.14), blurRadius: 70, spreadRadius: 6)],
                  ),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 56),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(title, textAlign: TextAlign.center, textDirection: dir,
                        style: _t(rtl ? 72 : 62, 800, color: Colors.white)),
                    const SizedBox(height: 20),
                    Container(width: 96, height: 2, color: _amber.withValues(alpha: 0.9)),
                    const SizedBox(height: 20),
                    Text(tagline, textAlign: TextAlign.center, textDirection: dir,
                        style: _t(30, 600, color: Colors.white.withValues(alpha: 0.66), ls: 0.6)),
                  ]),
                ),
              ),
              const Spacer(),
              Center(
                child: SizedBox(
                  width: 900,
                  child: Column(children: [
                    for (final line in days)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(line, textAlign: TextAlign.center, textDirection: dir,
                            maxLines: 1,
                            style: _t(30, 600, color: Colors.white.withValues(alpha: 0.72), ls: 0.4)),
                      ),
                  ]),
                ),
              ),
              const SizedBox(height: 40),
            ]),
          ),
        ),
        Positioned(
          left: 0, right: 0, bottom: 0, height: 220,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0xF2000000), Color(0xFF000000)]),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              Container(height: 2, color: _amber.withValues(alpha: 0.85)),
              Padding(
                padding: const EdgeInsets.fromLTRB(56, 24, 56, 32),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(meta, textDirection: TextDirection.ltr, style: _t(36, 700, color: _amber)),
                  const Spacer(),
                  Text(rtl ? 'برنامج جاهز' : 'Ready program',
                      textDirection: dir,
                      style: _t(26, 600, color: Colors.white.withValues(alpha: 0.5), ls: 0.8)),
                ]),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Rings extends CustomPainter {
  _Rings(this.sweep);
  final double sweep;
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2 - 60);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = Colors.white.withValues(alpha: 0.07);
    canvas.drawCircle(c, 470, p);
    canvas.drawCircle(c, 560, p);
    final a = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = _amber.withValues(alpha: 0.55);
    canvas.drawArc(Rect.fromCircle(center: c, radius: 470), -1.2, sweep, false, a);
    canvas.drawArc(Rect.fromCircle(center: c, radius: 560), 1.9, sweep * 0.6, false, a);
  }
  @override
  bool shouldRepaint(covariant _Rings old) => old.sweep != sweep;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('render program covers', (tester) async {
    final bytes = File('assets/fonts/Cairo-var.ttf').readAsBytesSync();
    final loader = FontLoader('Cairo')
      ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
    await loader.load();

    final raw = jsonDecode(File('assets/seed/programs.json').readAsStringSync()) as Map<String, dynamic>;
    final progs = (raw['programs'] as List).cast<Map<String, dynamic>>();
    Directory('assets/covers').createSync(recursive: true);

    tester.view.physicalSize = const Size(1080, 1350);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const sweeps = {
      'prog_ppl': 2.1, 'prog_ul': 1.4, 'prog_arnold': 2.8,
      'prog_fullbody': 1.9, 'prog_bro': 2.4, 'prog_phul': 1.1,
    };

    for (var i = 0; i < progs.length; i++) {
      final p = progs[i];
      final exs = [for (final d in (p['days'] as List)) ...(d['exercises'] as List)];
      final counts = <String, int>{};
      for (final e in exs.where((e) => (e['repsMax'] as int) <= 20)) {
        final k = '${e['sets']} × ${e['repsMin']}-${e['repsMax']}';
        counts[k] = (counts[k] ?? 0) + 1;
      }
      final top = counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
      final dayNames = (p['days'] as List);

      for (final rtl in [true, false]) {
        final target = (rtl ? p['cover_ar'] : p['cover_en']) as String;
        if (!target.contains('/gen_')) continue; // the user supplied this one
        final meta = rtl
            ? _ar('$top  ·  ${p['days_count']} أيام')
            : '$top  ·  ${p['days_count']} days';
        final names = dayNames
            .map((d) => (rtl ? d['name_ar'] : d['name_en']) as String)
            .map((n) => rtl
                ? n.replaceAll('يوم ', '').replaceAll(' A', ' أول').replaceAll(' B', ' ثاني').replaceAll(' C', ' ثالث')
                : n)
            .toList();
        // Two balanced lines, so no separator ever wraps alone.
        final half = (names.length / 2).ceil();
        final dayLines = [
          names.take(half).join('  ·  '),
          if (names.length > half) names.skip(half).join('  ·  '),
        ];
        final tagline = rtl ? _ar(p['tagline_ar'] as String) : p['tagline_en'] as String;
        final key = GlobalKey();
        await tester.pumpWidget(Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: RepaintBoundary(
            key: key,
            child: Cover(
              index: i + 1, total: progs.length,
              title: (rtl ? p['name_ar'] : p['name_en']) as String,
              tagline: tagline,
              meta: meta, days: dayLines, rtl: rtl,
              sweep: sweeps[p['id']] ?? 2.0,
            ),
          ),
        ));
        await tester.pumpAndSettle();
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final ratio = 1080 / boundary.size.width;
        await tester.runAsync(() async {
          final img = await boundary.toImage(pixelRatio: ratio);
          final data = await img.toByteData(format: ui.ImageByteFormat.png);
          File(target).writeAsBytesSync(data!.buffer.asUint8List());
        });
      }
    }
  });
}
