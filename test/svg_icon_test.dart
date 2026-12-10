import 'dart:io';

import 'package:dailygrid/ui/svg_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

String _svg(String body) => '<svg viewBox="0 0 24 24" fill="none">$body</svg>';

void main() {
  test('parses path commands, absolute and relative', () {
    final d = SvgDrawing.parse(
      _svg(
        '<path d="M2 2L10 2H12V4C12 6 10 8 8 8A2 2 0 0 1 6 10z'
        'm1 1l2 0h1v1c1 1 2 2 3 3a1 1 0 013 3Z"/>',
      ),
    );
    expect(d.shapes, hasLength(1));
    expect(d.shapes.single.filled, isFalse);
    final b = d.shapes.single.path.getBounds();
    expect(b.left, closeTo(2, 1e-6));
    expect(b.top, closeTo(2, 1e-6));
  });

  test('parses rect, circle, line and fill', () {
    final d = SvgDrawing.parse(
      _svg(
        '<rect x="3" y="3" width="18" height="18" rx="4"/>'
        '<circle cx="12" cy="12" r="2" fill="currentColor"/>'
        '<line x1="1" y1="2" x2="3" y2="4"/>',
      ),
    );
    expect(d.shapes.map((s) => s.filled), [false, true, false]);
    expect(d.shapes[0].path.getBounds(), const Rect.fromLTWH(3, 3, 18, 18));
    expect(
      d.shapes[1].path.getBounds(),
      Rect.fromCircle(center: const Offset(12, 12), radius: 2),
    );
  });

  test('rejects numbers after Z instead of looping', () {
    expect(
      () => SvgDrawing.parse(_svg('<path d="M0 0L1 1Z 5 5"/>')),
      throwsFormatException,
    );
  });

  test('rejects anything outside the subset', () {
    expect(() => SvgDrawing.parse(_svg('<g/>')), throwsFormatException);
    expect(
      () => SvgDrawing.parse(_svg('<polygon points="0,0 1,1"/>')),
      throwsFormatException,
    );
    expect(
      () => SvgDrawing.parse(_svg('<path d="M0 0S1 1 2 2"/>')),
      throwsFormatException,
    );
    expect(
      () => SvgDrawing.parse(_svg('<circle cx="1" cy="1" r="1" fill="red"/>')),
      throwsFormatException,
    );
  });

  test('every icon in assets/icons parses', () {
    final files = Directory('assets/icons')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.svg'))
        .toList();
    expect(files, isNotEmpty);
    for (final f in files) {
      expect(
        SvgDrawing.parse(f.readAsStringSync()).shapes,
        isNotEmpty,
        reason: f.path,
      );
    }
    for (final name in SvgIcons.names) {
      expect(File('assets/icons/$name.svg').existsSync(), isTrue);
    }
  });

  for (final name in ['crowns', 'bridges', 'mines']) {
    test('the $name icon is on the 24 grid and stays inside it', () {
      final d = SvgDrawing.parse(
        File('assets/icons/$name.svg').readAsStringSync(),
      );
      expect(SvgIcons.names, contains(name));
      for (final shape in d.shapes) {
        final b = shape.path.getBounds();
        expect(b.left, greaterThanOrEqualTo(1));
        expect(b.top, greaterThanOrEqualTo(1));
        expect(b.right, lessThanOrEqualTo(23));
        expect(b.bottom, lessThanOrEqualTo(23));
      }
    });
  }

  testWidgets('paints in the colour of the IconTheme', (tester) async {
    await tester.runAsync(() => SvgIcons.load(rootBundle));
    for (final name in ['sudoku', 'crowns', 'bridges', 'mines']) {
      for (final color in [Colors.black, Colors.white]) {
        await tester.pumpWidget(
          IconTheme(
            data: IconThemeData(color: color),
            child: SvgIcon(name, size: 48),
          ),
        );
        expect(find.byType(SvgIcon), paints..path(color: color));
      }
    }
  });
}
