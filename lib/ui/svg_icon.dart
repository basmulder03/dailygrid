import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// One shape of an icon: always stroked, filled only with `fill="currentColor"`.
class SvgShape {
  const SvgShape(this.path, {required this.filled});

  final Path path;
  final bool filled;
}

/// An icon on a 24 by 24 grid, stroked 2 wide with round caps and joins.
class SvgDrawing {
  const SvgDrawing(this.shapes);

  final List<SvgShape> shapes;

  static const double grid = 24;
  static const double strokeWidth = 2;

  /// Parses the restricted subset of SVG the icons use: `path` (M L H V C A Z,
  /// absolute and relative), `rect` (with `rx`), `circle` and `line`. Anything
  /// else throws a [FormatException].
  factory SvgDrawing.parse(String source) {
    final text = source
        .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '')
        .replaceAll(RegExp(r'<\?.*?\?>', dotAll: true), '');
    final shapes = <SvgShape>[];
    for (final m in RegExp(r'<([A-Za-z][\w:-]*)([^>]*)>').allMatches(text)) {
      final name = m.group(1)!;
      if (name == 'svg') continue;
      final attrs = {
        for (final a in RegExp(
          r'([\w:-]+)\s*=\s*"([^"]*)"',
        ).allMatches(m.group(2)!))
          a.group(1)!: a.group(2)!,
      };
      final fill = attrs['fill'];
      if (fill != null && fill != 'currentColor' && fill != 'none') {
        throw FormatException('Unsupported fill "$fill"');
      }
      double n(String key, [double? fallback]) {
        final v = attrs[key];
        if (v == null && fallback != null) return fallback;
        return double.parse(v ?? (throw FormatException('Missing $key')));
      }

      final Path path;
      switch (name) {
        case 'path':
          path = _path(attrs['d'] ?? (throw const FormatException('No d')));
        case 'rect':
          final rx = n('rx', 0);
          final rect = Rect.fromLTWH(
            n('x', 0),
            n('y', 0),
            n('width'),
            n('height'),
          );
          path = Path()
            ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(rx)));
        case 'circle':
          path = Path()
            ..addOval(
              Rect.fromCircle(
                center: Offset(n('cx', 0), n('cy', 0)),
                radius: n('r'),
              ),
            );
        case 'line':
          path = Path()
            ..moveTo(n('x1'), n('y1'))
            ..lineTo(n('x2'), n('y2'));
        default:
          throw FormatException('Unsupported element <$name>');
      }
      shapes.add(SvgShape(path, filled: fill == 'currentColor'));
    }
    return SvgDrawing(shapes);
  }

  static Path _path(String d) {
    final tokens = RegExp(
      r'[MmLlHhVvCcAaZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?',
    ).allMatches(d).map((m) => m.group(0)!).toList();
    final rest = d.replaceAll(
      RegExp(
        r'[MmLlHhVvCcAaZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?|[\s,]',
      ),
      '',
    );
    if (rest.isNotEmpty) throw FormatException('Unsupported path data "$d"');
    final path = Path();
    var i = 0;
    var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
    String? cmd;
    bool isCmd(String t) => RegExp(r'[A-Za-z]').hasMatch(t);
    double num() {
      if (i >= tokens.length || isCmd(tokens[i])) {
        throw FormatException('Missing number in "$d"');
      }
      return double.parse(tokens[i++]);
    }

    // Arc flags may be written without separators ("013"), so read one digit.
    bool flag() {
      if (i >= tokens.length) throw FormatException('Missing flag in "$d"');
      final t = tokens[i];
      if (t == '0' || t == '1') {
        i++;
        return t == '1';
      }
      if (t.length > 1 && (t[0] == '0' || t[0] == '1') && !t.contains('.')) {
        tokens[i] = t.substring(1);
        return t[0] == '1';
      }
      throw FormatException('Bad arc flag in "$d"');
    }

    while (i < tokens.length) {
      if (isCmd(tokens[i])) {
        cmd = tokens[i++];
      } else if (cmd == 'Z' || cmd == 'z') {
        throw FormatException('Numbers after Z in "$d"');
      }
      if (cmd == null) throw FormatException('Path must start with M: "$d"');
      final rel = cmd == cmd.toLowerCase();
      final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
      switch (cmd.toUpperCase()) {
        case 'M':
          x = ox + num();
          y = oy + num();
          path.moveTo(x, y);
          startX = x;
          startY = y;
          cmd = rel ? 'l' : 'L';
        case 'L':
          x = ox + num();
          y = oy + num();
          path.lineTo(x, y);
        case 'H':
          x = ox + num();
          path.lineTo(x, y);
        case 'V':
          y = oy + num();
          path.lineTo(x, y);
        case 'C':
          final x1 = ox + num(), y1 = oy + num();
          final x2 = ox + num(), y2 = oy + num();
          x = ox + num();
          y = oy + num();
          path.cubicTo(x1, y1, x2, y2, x, y);
        case 'A':
          final rx = num(), ry = num(), rot = num();
          final large = flag(), sweep = flag();
          x = ox + num();
          y = oy + num();
          path.arcToPoint(
            Offset(x, y),
            radius: Radius.elliptical(rx, ry),
            rotation: rot * math.pi / 180,
            largeArc: large,
            clockwise: sweep,
          );
        case 'Z':
          path.close();
          x = startX;
          y = startY;
        default:
          throw FormatException('Unsupported command $cmd');
      }
    }
    return path;
  }
}

/// The parsed icons of `assets/icons`, loaded once before the first frame.
class SvgIcons {
  const SvgIcons._();

  static const names = [
    'lights_out',
    'sudoku',
    'takuzu',
    'crowns',
    'bridges',
    'mines',
    'app',
  ];

  static final Map<String, SvgDrawing> _cache = {};

  static Future<void> load(
    AssetBundle bundle, [
    Iterable<String>? which,
  ]) async {
    for (final name in which ?? names) {
      if (_cache.containsKey(name)) continue;
      final source = await bundle.loadString('assets/icons/$name.svg');
      _cache[name] = SvgDrawing.parse(source);
    }
  }

  static SvgDrawing get(String name) =>
      _cache[name] ?? (throw StateError('Icon "$name" is not loaded'));
}

/// The icon [name], [size] logical pixels square, in the colour of the
/// surrounding [IconTheme].
class SvgIcon extends StatelessWidget {
  const SvgIcon(this.name, {super.key, this.size = 24});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final color = (theme.color ?? const Color(0xFF000000)).withValues(
      alpha: (theme.opacity ?? 1) * (theme.color?.a ?? 1),
    );
    return Semantics(
      excludeSemantics: true,
      child: CustomPaint(
        size: Size.square(size),
        painter: _IconPainter(SvgIcons.get(name), color),
      ),
    );
  }
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.drawing, this.color);

  final SvgDrawing drawing;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / SvgDrawing.grid, size.height / SvgDrawing.grid);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = SvgDrawing.strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final fill = Paint()
      ..style = PaintingStyle.fill
      ..color = color;
    for (final shape in drawing.shapes) {
      if (shape.filled) canvas.drawPath(shape.path, fill);
      canvas.drawPath(shape.path, stroke);
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.drawing != drawing || old.color != color;
}
