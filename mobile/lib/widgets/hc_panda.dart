import 'dart:math';
import 'package:flutter/material.dart';

enum PandaMood { happy, cheer, thinking }

/// Original vector Panda mascot with subtle idle bounce animation.
class HCPandaMascot extends StatefulWidget {
  final double size;
  final PandaMood mood;
  final bool animate;

  const HCPandaMascot({
    super.key,
    this.size = 120,
    this.mood = PandaMood.happy,
    this.animate = true,
  });

  @override
  State<HCPandaMascot> createState() => _HCPandaMascotState();
}

class _HCPandaMascotState extends State<HCPandaMascot> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    if (widget.animate) {
      _ctrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final dy = widget.animate ? sin(_ctrl.value * pi) * -5.0 : 0.0;
        return Transform.translate(
          offset: Offset(0, dy),
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: CustomPaint(
              painter: _PandaPainter(mood: widget.mood),
            ),
          ),
        );
      },
    );
  }
}

class _PandaPainter extends CustomPainter {
  final PandaMood mood;
  _PandaPainter({required this.mood});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const dark = Color(0xFF23272B);
    const green = Color(0xFF00D592);
    const greenDark = Color(0xFF00AF78);

    // Soft mint halo behind mascot
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.55),
      w * 0.44,
      Paint()..color = green.withValues(alpha: 0.16),
    );

    // Optional gold crown for cheer mood
    if (mood == PandaMood.cheer) {
      final crown = Path()
        ..moveTo(w * 0.34, h * 0.24)
        ..lineTo(w * 0.39, h * 0.08)
        ..lineTo(w * 0.50, h * 0.17)
        ..lineTo(w * 0.61, h * 0.08)
        ..lineTo(w * 0.66, h * 0.24)
        ..close();
      canvas.drawPath(crown, Paint()..color = const Color(0xFFFFC611));
      canvas.drawPath(
        crown,
        Paint()
          ..color = const Color(0xFFE69500)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    // Ears
    canvas.drawCircle(Offset(w * 0.25, h * 0.31), w * 0.125, Paint()..color = dark);
    canvas.drawCircle(Offset(w * 0.75, h * 0.31), w * 0.125, Paint()..color = dark);

    // Small body with green scarf
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.85), width: w * 0.52, height: h * 0.28),
      Paint()..color = dark,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.88), width: w * 0.32, height: h * 0.18),
      Paint()..color = Colors.white,
    );
    // Green collar band
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.5, h * 0.77), width: w * 0.40, height: h * 0.09),
        Radius.circular(w * 0.05),
      ),
      Paint()..color = green,
    );
    // Little gold bell on collar
    canvas.drawCircle(Offset(w * 0.5, h * 0.80), w * 0.04, Paint()..color = const Color(0xFFFFE600));

    // White Head
    final headRect = Rect.fromCenter(center: Offset(w * 0.5, h * 0.52), width: w * 0.68, height: h * 0.56);
    canvas.drawOval(headRect, Paint()..color = Colors.white);
    canvas.drawOval(
      headRect,
      Paint()
        ..color = greenDark.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Eye patches
    canvas.save();
    canvas.translate(w * 0.35, h * 0.50);
    canvas.rotate(-0.18);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 0.18, height: h * 0.21), Paint()..color = dark);
    canvas.restore();

    canvas.save();
    canvas.translate(w * 0.65, h * 0.50);
    canvas.rotate(0.18);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 0.18, height: h * 0.21), Paint()..color = dark);
    canvas.restore();

    // Eyes
    if (mood == PandaMood.cheer) {
      final arcPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.028
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(Rect.fromCenter(center: Offset(w * 0.36, h * 0.50), width: w * 0.08, height: h * 0.07), pi, pi, false, arcPaint);
      canvas.drawArc(Rect.fromCenter(center: Offset(w * 0.64, h * 0.50), width: w * 0.08, height: h * 0.07), pi, pi, false, arcPaint);
    } else {
      canvas.drawCircle(Offset(w * 0.365, h * 0.48), w * 0.036, Paint()..color = Colors.white);
      canvas.drawCircle(Offset(w * 0.635, h * 0.48), w * 0.036, Paint()..color = Colors.white);
      canvas.drawCircle(Offset(w * 0.38, h * 0.525), w * 0.015, Paint()..color = Colors.white.withValues(alpha: 0.7));
      canvas.drawCircle(Offset(w * 0.62, h * 0.525), w * 0.015, Paint()..color = Colors.white.withValues(alpha: 0.7));
    }

    // Rosy cheeks
    final cheekPaint = Paint()..color = const Color(0xFFFF8AA5).withValues(alpha: 0.55);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.25, h * 0.59), width: w * 0.11, height: h * 0.065), cheekPaint);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.75, h * 0.59), width: w * 0.11, height: h * 0.065), cheekPaint);

    // Nose
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.58), width: w * 0.095, height: h * 0.06),
      Paint()..color = dark,
    );

    // Mouth
    final mouthPaint = Paint()
      ..color = dark
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.022
      ..strokeCap = StrokeCap.round;
    if (mood == PandaMood.thinking) {
      canvas.drawLine(Offset(w * 0.45, h * 0.65), Offset(w * 0.55, h * 0.64), mouthPaint);
    } else {
      final mouth = Path()
        ..moveTo(w * 0.42, h * 0.63)
        ..quadraticBezierTo(w * 0.46, h * 0.68, w * 0.50, h * 0.64)
        ..quadraticBezierTo(w * 0.54, h * 0.68, w * 0.58, h * 0.63);
      canvas.drawPath(mouth, mouthPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _PandaPainter oldDelegate) => oldDelegate.mood != mood;
}
