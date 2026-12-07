import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

enum ChefRobotMood { idle, thinking, recommending, celebrating, calm }

class ChefRobotAvatar extends StatefulWidget {
  const ChefRobotAvatar({
    super.key,
    required this.size,
    this.mood = ChefRobotMood.idle,
  });

  final double size;
  final ChefRobotMood mood;

  @override
  State<ChefRobotAvatar> createState() => _ChefRobotAvatarState();
}

class _ChefRobotAvatarState extends State<ChefRobotAvatar>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(vsync: this);
  Timer? _blink;
  bool _animate = false;

  @override
  void initState() {
    super.initState();
    _motion.addStatusListener((status) {
      if (status == AnimationStatus.completed) _scheduleBlink();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context);
    if (_animate == animate) return;
    _animate = animate;
    if (animate) {
      _react();
    } else {
      _blink?.cancel();
      _motion.reset();
    }
  }

  @override
  void didUpdateWidget(covariant ChefRobotAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.mood != oldWidget.mood) _react();
  }

  void _react() {
    _blink?.cancel();
    _motion.reset();
    if (!_animate) return;
    switch (widget.mood) {
      case ChefRobotMood.idle:
        _scheduleBlink();
      case ChefRobotMood.thinking:
      case ChefRobotMood.recommending:
      case ChefRobotMood.celebrating:
      case ChefRobotMood.calm:
        _motion.duration = const Duration(milliseconds: 330);
        _motion.forward();
    }
  }

  void _scheduleBlink() {
    _blink?.cancel();
    if (!_animate || widget.mood != ChefRobotMood.idle) return;
    _blink = Timer(const Duration(seconds: 6), () {
      _motion.duration = const Duration(milliseconds: 160);
      _motion.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _blink?.cancel();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: widget.size,
    child: RepaintBoundary(
      child: AnimatedBuilder(
        animation: _motion,
        builder: (_, _) {
          final phase = _animate ? math.sin(math.pi * _motion.value) : 0.0;
          return Transform.translate(
            offset: Offset(
              0,
              widget.mood == ChefRobotMood.celebrating ? -2.5 * phase : 0,
            ),
            child: CustomPaint(painter: _ChefRobotPainter(widget.mood, phase)),
          );
        },
      ),
    ),
  );
}

class _ChefRobotPainter extends CustomPainter {
  const _ChefRobotPainter(this.mood, this.phase);

  final ChefRobotMood mood;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 64, size.height / 64);
    const center = Offset(32, 32);
    const bounds = Rect.fromLTWH(0, 0, 64, 64);
    final paint = Paint();
    canvas.drawCircle(
      center,
      31,
      paint
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF39B98D), Color(0xFF087755), Color(0xFF064438)],
        ).createShader(bounds),
    );
    canvas.drawCircle(
      center,
      30.5,
      paint
        ..shader = null
        ..color = const Color(0x8097F5D0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    paint.style = PaintingStyle.fill;

    final hat = Path()
      ..moveTo(22, 29)
      ..lineTo(21, 24)
      ..cubicTo(12, 23, 15, 12, 23, 14)
      ..cubicTo(26, 6, 38, 6, 41, 14)
      ..cubicTo(49, 12, 52, 23, 43, 24)
      ..lineTo(42, 29)
      ..close();
    canvas.drawPath(
      hat,
      paint
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xFFCFEEE2)],
        ).createShader(const Rect.fromLTWH(15, 8, 34, 21)),
    );

    paint
      ..shader = null
      ..color = const Color(0xFFA7E9D2);
    for (final x in [13.0, 46.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, 35, 5, 10),
          const Radius.circular(2.5),
        ),
        paint,
      );
    }
    const shell = Rect.fromLTWH(16, 27, 32, 25);
    canvas.drawRRect(
      RRect.fromRectAndRadius(shell, const Radius.circular(10)),
      paint
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF2FFF9), Color(0xFF8BCEB8)],
        ).createShader(shell),
    );
    const visor = Rect.fromLTWH(19, 31, 26, 17);
    canvas.drawRRect(
      RRect.fromRectAndRadius(visor, const Radius.circular(7)),
      paint
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF174C49), Color(0xFF092D2D)],
        ).createShader(visor),
    );
    paint
      ..shader = null
      ..color = const Color(0xFFD1FFEC);
    for (final x in [26.0, 38.0]) {
      final shift = mood == ChefRobotMood.thinking ? 1.7 * phase : 0.0;
      final height = switch (mood) {
        ChefRobotMood.idle => 4.6 - phase * 3.6,
        ChefRobotMood.calm => 3.7,
        _ => 4.6,
      };
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x + shift, 37),
          width: 3.4,
          height: height,
        ),
        paint,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(29.5, 42)
        ..quadraticBezierTo(
          32,
          switch (mood) {
            ChefRobotMood.recommending ||
            ChefRobotMood.celebrating => 45 + 2 * phase,
            ChefRobotMood.thinking || ChefRobotMood.calm => 43.5,
            _ => 45,
          },
          34.5,
          42,
        ),
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ChefRobotPainter oldDelegate) =>
      mood != oldDelegate.mood || phase != oldDelegate.phase;
}
