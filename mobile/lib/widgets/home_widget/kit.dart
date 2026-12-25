/// Small drawing tools the layouts' home screen widgets share (designs_*.dart)
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'spec.dart';

/// The widget's own corners, as the launcher's other widgets
const widgetRadius = 22.0;

Paint fill(Color color) => Paint()..color = color;

Paint stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width;

Paint soft(Color color, double blur) => Paint()
  ..color = color
  ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);

/// The widget's rounded box
RRect widgetBox(Size size, [double radius = widgetRadius]) =>
    RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));

void clipWidget(Canvas canvas, Size size, [double radius = widgetRadius]) => canvas.clipRRect(widgetBox(size, radius));

/// Numbers from 0 to 1, the same every time for a seed
double Function() seeded(int seed) {
  var state = seed * 7919 + 17;
  return () {
    state = (state * 16807) % 2147483647;
    return state / 2147483647;
  };
}

/// Specks over [rect]: [count] dots of [color], their alpha and size picked at random
void specks(Canvas canvas, Rect rect, Color color, int count, int seed, {double min = 0.3, double max = 0.9, double alpha = 1}) {
  final random = seeded(seed);
  final paint = Paint();
  for (var k = 0; k < count; k++) {
    final at = Offset(rect.left + random() * rect.width, rect.top + random() * rect.height);
    paint.color = color.withValues(alpha: color.a * alpha * (0.35 + random() * 0.65));
    canvas.drawCircle(at, min + random() * (max - min), paint);
  }
}

/// Short strokes in all directions, as fibres of felt or paper
void fibres(Canvas canvas, Rect rect, Color color, int count, int seed, {double length = 3, double width = 0.5}) {
  final random = seeded(seed);
  final paint = Paint()
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;
  for (var k = 0; k < count; k++) {
    final at = Offset(rect.left + random() * rect.width, rect.top + random() * rect.height);
    final a = random() * math.pi;
    final l = length * (0.4 + random() * 0.8);
    paint.color = color.withValues(alpha: color.a * (0.3 + random() * 0.7));
    canvas.drawLine(at, at + Offset(math.cos(a) * l, math.sin(a) * l), paint);
  }
}

/// Darker edges round [rect], as a lamp lights the middle
void vignette(Canvas canvas, Rect rect, Color edge, {double from = 0.55, Alignment center = Alignment.center}) {
  canvas.drawRect(
    rect,
    Paint()
      ..shader = RadialGradient(center: center, radius: 0.85, colors: [edge.withValues(alpha: 0), edge], stops: [from, 1])
          .createShader(rect),
  );
}

/// A star of [points] points round [c]
Path starPath(Offset c, double outer, double inner, {int points = 5, double turn = -math.pi / 2}) {
  final path = Path();
  for (var k = 0; k < points * 2; k++) {
    final r = k.isEven ? outer : inner;
    final a = turn + k * math.pi / points;
    final p = c + Offset(r * math.cos(a), r * math.sin(a));
    k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  return path..close();
}

/// A square stood on its point
Path diamondPath(Offset c, double halfWidth, [double? halfHeight]) {
  final hh = halfHeight ?? halfWidth;
  return Path()
    ..moveTo(c.dx, c.dy - hh)
    ..lineTo(c.dx + halfWidth, c.dy)
    ..lineTo(c.dx, c.dy + hh)
    ..lineTo(c.dx - halfWidth, c.dy)
    ..close();
}

/// A dashed line from [a] to [b]
void dashed(Canvas canvas, Offset a, Offset b, Paint paint, {double dash = 3, double gap = 3}) {
  final length = (b - a).distance;
  if (length == 0) return;
  final unit = (b - a) / length;
  for (var d = 0.0; d < length; d += dash + gap) {
    canvas.drawLine(a + unit * d, a + unit * math.min(d + dash, length), paint);
  }
}

/// A dashed path
void dashedPath(Canvas canvas, Path path, Paint paint, {double dash = 3, double gap = 3}) {
  for (final metric in path.computeMetrics()) {
    for (var d = 0.0; d < metric.length; d += dash + gap) {
      canvas.drawPath(metric.extractPath(d, math.min(d + dash, metric.length)), paint);
    }
  }
}

/// The chrome's own words, laid with their top left at [at] (or their top middle or right by [align])
Size words(Canvas canvas, String text, TextStyle style, Offset at, {TextAlign align = TextAlign.left, double angle = 0}) {
  final painter = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
  final dx = switch (align) { TextAlign.center => -painter.width / 2, TextAlign.right => -painter.width, _ => 0.0 };
  canvas.save();
  canvas.translate(at.dx, at.dy);
  if (angle != 0) canvas.rotate(angle * math.pi / 180);
  painter.paint(canvas, Offset(dx, 0));
  canvas.restore();
  final size = painter.size;
  painter.dispose();
  return size;
}

/// A font's style for the chrome's words
TextStyle letters(WidgetFont font, double size, Color color, {double spacing = 0}) => font.style(size, color, spacing: spacing);

/// [canvas] turned [degrees] round [center] while [draw] runs
void turned(Canvas canvas, Offset center, double degrees, void Function() draw) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(degrees * math.pi / 180);
  canvas.translate(-center.dx, -center.dy);
  draw();
  canvas.restore();
}

Color mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

List<double> _even(List<Color> colors, List<double>? stops) =>
    stops ?? [for (var k = 0; k < colors.length; k++) k / (colors.length - 1)];

/// A vertical gradient over [rect]
Paint vertical(Rect rect, List<Color> colors, [List<double>? stops]) =>
    Paint()..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter, colors, _even(colors, stops));

/// A horizontal gradient over [rect]
Paint horizontal(Rect rect, List<Color> colors, [List<double>? stops]) =>
    Paint()..shader = ui.Gradient.linear(rect.centerLeft, rect.centerRight, colors, _even(colors, stops));

/// A diagonal gradient over [rect]
Paint diagonal(Rect rect, List<Color> colors, [List<double>? stops]) =>
    Paint()..shader = ui.Gradient.linear(rect.topLeft, rect.bottomRight, colors, _even(colors, stops));

/// A soft shadow under a rounded box
void dropShadow(Canvas canvas, RRect box, {Color color = const Color(0x66000000), double blur = 6, Offset offset = const Offset(0, 3)}) =>
    canvas.drawRRect(box.shift(offset), soft(color, blur));

/// A glow, as a wide soft stroke
void glowPath(Canvas canvas, Path path, Color color, double width, double blur) => canvas.drawPath(
    path,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur));

/// A four pointed sparkle
void sparkle(Canvas canvas, Offset c, double r, Color color) {
  canvas.drawPath(starPath(c, r, r * 0.22, points: 4), fill(color));
}

/// The widgets' sizes in a reference box: [u] scales the layouts made at 168 high
double unit(Size size) => (size.height / 168).clamp(0.62, 1.3);
