import 'dart:math' as math;

import 'package:flutter/material.dart';

class ChefSteamPainter extends CustomPainter {
  ChefSteamPainter(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const colors = [Color(0xFFA0E8CC), Colors.white, Color(0xFFC4F6E1)];
    for (var trail = 0; trail < 3; trail++) {
      final time = ((progress.value - .12 - trail * .04) / .78).clamp(0.0, 1.0);
      if (time == 0 || time == 1) continue;
      final alpha = math.sin(math.pi * time);
      final x = size.width / 2 + (trail - 1) * (13 + time * 4);
      final y = size.height - 5 - time * (trail == 1 ? 36 : 31);
      final sway = trail == 1 ? -7.0 : 6.0;
      final path = Path()
        ..moveTo(x, y)
        ..cubicTo(x + sway, y - 6, x - sway, y - 10, x + sway / 2, y - 18);
      canvas.drawPath(
        path,
        paint
          ..color = const Color(0xFF167F67).withValues(alpha: alpha * .25)
          ..strokeWidth = 5
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.7),
      );
      canvas.drawPath(
        path,
        paint
          ..color = colors[trail].withValues(alpha: alpha * .86)
          ..strokeWidth = trail == 1 ? 2.5 : 2
          ..maskFilter = null,
      );
    }
  }

  @override
  bool shouldRepaint(ChefSteamPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
