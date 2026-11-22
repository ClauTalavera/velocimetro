import 'dart:math' as math;

import 'package:flutter/material.dart';

class GaugePainter extends CustomPainter {
  GaugePainter({
    required this.speed,
    required this.maxScale,
    required this.maxMark,
  });

  final double speed;
  final double maxScale;
  final double maxMark;

  static const _startAngle = math.pi * 0.75;
  static const _sweep = math.pi * 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;
    final clamped = speed.clamp(0, maxScale);
    final progress = clamped / maxScale;

    final trackRect = Rect.fromCircle(center: center, radius: radius - 18);

    final glow = Paint()
      ..color = const Color(0xFF00E5FF).withValues(alpha: 0.08)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 28;
    canvas.drawArc(trackRect, _startAngle, _sweep, false, glow);

    final track = Paint()
      ..color = const Color(0xFF1C2333)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(trackRect, _startAngle, _sweep, false, track);

    final warning = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        transform: const GradientRotation(_startAngle - 0.08),
        colors: const [
          Color(0xFF00E5FF),
          Color(0xFF4DFFB5),
          Color(0xFFFFC107),
          Color(0xFFFF3D5A),
        ],
        stops: const [0.0, 0.42, 0.68, 1.0],
      ).createShader(trackRect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(trackRect, _startAngle, _sweep * progress, false, warning);

    _drawTicks(canvas, center, radius, maxScale);

    if (maxMark > 0) {
      final maxProgress = (maxMark / maxScale).clamp(0.0, 1.0);
      final maxAngle = _startAngle + _sweep * maxProgress;
      final inner = Offset(
        center.dx + math.cos(maxAngle) * (radius - 38),
        center.dy + math.sin(maxAngle) * (radius - 38),
      );
      final outer = Offset(
        center.dx + math.cos(maxAngle) * (radius - 8),
        center.dy + math.sin(maxAngle) * (radius - 8),
      );
      canvas.drawLine(
        inner,
        outer,
        Paint()
          ..color = const Color(0xFFFFC107)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }

    _drawNeedle(canvas, center, radius, progress);
  }

  void _drawTicks(Canvas canvas, Offset center, double radius, double max) {
    const tickCount = 24;
    final labelEvery = max >= 200 ? 40 : 30;
    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    for (var i = 0; i <= tickCount; i++) {
      final t = i / tickCount;
      final angle = _startAngle + _sweep * t;
      final isMajor = i % 2 == 0;
      final outer = radius - 8;
      final inner = radius - (isMajor ? 28 : 18);
      final p1 = Offset(
        center.dx + math.cos(angle) * inner,
        center.dy + math.sin(angle) * inner,
      );
      final p2 = Offset(
        center.dx + math.cos(angle) * outer,
        center.dy + math.sin(angle) * outer,
      );
      final inRed = t >= 0.72;
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = inRed ? const Color(0xFFFF5A73) : const Color(0xFF8EA0C2)
          ..strokeWidth = isMajor ? 2.4 : 1.2
          ..strokeCap = StrokeCap.round,
      );

      final value = (max * t).round();
      if (isMajor && value % labelEvery == 0) {
        textPainter.text = TextSpan(
          text: '$value',
          style: TextStyle(
            color: inRed ? const Color(0xFFFF8A9A) : const Color(0xFFD5DEF0),
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
        );
        textPainter.layout();
        final labelR = radius - 46;
        final offset = Offset(
          center.dx + math.cos(angle) * labelR - textPainter.width / 2,
          center.dy + math.sin(angle) * labelR - textPainter.height / 2,
        );
        textPainter.paint(canvas, offset);
      }
    }
  }

  void _drawNeedle(Canvas canvas, Offset center, double radius, double progress) {
    final angle = _startAngle + _sweep * progress;
    final tip = Offset(
      center.dx + math.cos(angle) * (radius - 36),
      center.dy + math.sin(angle) * (radius - 36),
    );
    final tail = Offset(
      center.dx - math.cos(angle) * 28,
      center.dy - math.sin(angle) * 28,
    );

    canvas.drawLine(
      tail,
      tip,
      Paint()
        ..color = const Color(0xFFFF3D5A).withValues(alpha: 0.28)
        ..strokeWidth = 10
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8)
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      tail,
      tip,
      Paint()
        ..color = const Color(0xFFFF4D67)
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(center, 16, Paint()..color = const Color(0xFF101622));
    canvas.drawCircle(
      center,
      16,
      Paint()
        ..color = const Color(0xFF00E5FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(center, 6, Paint()..color = const Color(0xFFE8F7FF));
  }

  @override
  bool shouldRepaint(covariant GaugePainter oldDelegate) {
    return oldDelegate.speed != speed ||
        oldDelegate.maxScale != maxScale ||
        oldDelegate.maxMark != maxMark;
  }
}
