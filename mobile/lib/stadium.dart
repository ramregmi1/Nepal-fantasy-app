import 'dart:math';
import 'package:flutter/material.dart';

/// Draw in a normalized landscape so the ridge follows the right edge.
class Stadium extends CustomPainter {
  const Stadium();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.clipRect(rect);
    canvas.scale(size.width / 400, size.height / 300);
    final p = Paint();
    void face(int color, List<double> pts) {
      final path = Path()..moveTo(pts.first, pts[1]);
      for (int i = 2; i < pts.length; i += 2) {
        path.lineTo(pts[i], pts[i + 1]);
      }
      canvas.drawPath(path..close(), p..color = Color(color));
    }

    const sky = Rect.fromLTWH(0, 0, 400, 300);
    canvas.drawRect(
        sky,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xff081426),
                Color(0xff254579),
                Color(0xffec6177),
                Color(0xff081426)
              ],
              stops: [
                0,
                .42,
                .63,
                1
              ]).createShader(sky));
    final rng = Random(8);
    for (var i = 0; i < 90; i++) {
      canvas.drawCircle(Offset(rng.nextDouble() * 400, rng.nextDouble() * 140),
          rng.nextDouble(), p..color = Colors.white54);
    }
    canvas.drawCircle(
        const Offset(290, 120), 55, p..color = const Color(0xffff5164));
    for (int i = -1; i < 6; i++) {
      final x = i * 80.0;
      face(0xff394e82,
          [x - 100, 205, x, 119 + rng.nextDouble() * 42, x + 130, 205]);
    }
    void summit(double x, double y, double k) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(k);
      face(0xff182f56, [
        -180,
        150,
        -82,
        70,
        -67,
        65,
        -40,
        29,
        -31,
        33,
        0,
        0,
        31,
        41,
        45,
        46,
        94,
        108,
        160,
        150
      ]);
      face(0xff94bdde, [
        -180,
        150,
        -82,
        70,
        -67,
        65,
        -40,
        29,
        -31,
        33,
        0,
        0,
        -25,
        51,
        -19,
        48,
        -61,
        105,
        -52,
        80,
        -111,
        122,
        -97,
        101
      ]);
      face(0xfffbe7dd, [
        -89,
        81,
        -40,
        29,
        -31,
        33,
        0,
        0,
        -23,
        35,
        -33,
        43,
        -36,
        40,
        -63,
        70,
        -51,
        50
      ]);
      face(0xff577ca9, [
        0,
        0,
        31,
        41,
        45,
        46,
        94,
        108,
        51,
        72,
        56,
        84,
        20,
        38,
        29,
        62,
        3,
        23,
        -6,
        38
      ]);
      face(0xff365684, [-19, 48, -32, 82, 3, 45, -28, 106, -74, 133]);
      canvas.restore();
    }

    summit(130, 102, .86);
    summit(333, 55, 1.22);
    summit(222, 109, .86);
    summit(407, 102, .86);
    face(0xff0b1d38, [0, 163, 148, 200, 299, 196, 400, 158, 400, 300, 0, 300]);
    for (int i = 0; i < 1200; i++) {
      final x = rng.nextDouble() * 400;
      canvas.drawRect(
          Rect.fromLTWH(
              x, 202 + rng.nextDouble() * 22 - pow((x - 200) / 36, 2), 1.4, 1),
          p..color = i % 3 == 0 ? Colors.white54 : const Color(0xff467fab));
    }
    for (final x in [38.0, 362.0]) {
      canvas.drawRect(
          Rect.fromLTWH(x - 2, 155, 4, 52), p..color = const Color(0xff152843));
      canvas.drawCircle(
          Offset(x, 155),
          54,
          Paint()
            ..shader = const RadialGradient(colors: [
              Colors.white,
              Color(0x804eddf8),
              Colors.transparent
            ]).createShader(
                Rect.fromCircle(center: Offset(x, 155), radius: 54)));
      for (int i = -3; i <= 3; i++) {
        for (int j = -1; j <= 1; j++) {
          canvas.drawCircle(
              Offset(x + i * 5, 155 + j * 5), 2, p..color = Colors.white);
        }
      }
    }
    face(0xff168275, [0, 224, 400, 224, 400, 300, 0, 300]);
    for (int i = -4; i < 4; i += 2) {
      final x = i * 55.0;
      face(0xff126d68,
          [200 + x, 224, 255 + x, 224, 310 + 2 * x, 300, 200 + 2 * x, 300]);
    }
    canvas.drawPath(
        Path()
          ..moveTo(-5, 270)
          ..lineTo(75, 230)
          ..lineTo(325, 230)
          ..lineTo(405, 270)
          ..moveTo(200, 230)
          ..lineTo(200, 300)
          ..addOval(const Rect.fromLTWH(155, 244, 90, 26)),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.white54);
    canvas.drawRect(
        sky,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00081426), Color(0xff081426)],
              stops: [.74, 1]).createShader(sky));
  }

  @override
  bool shouldRepaint(Stadium oldDelegate) => false;
}
