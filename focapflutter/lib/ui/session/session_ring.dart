import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:focapflutter/core/theme/app_colors.dart';

class SessionRing extends StatelessWidget {
  const SessionRing({required this.fraction, required this.child, super.key});

  final double fraction;
  final Widget child;

  static const double box = 290;
  static const double ringDiameter = 280;
  static const double stroke = 16;
  static const double innerDiameter = 222;
  static const Size capSize = Size(158, 46);
  static const double capCentreY = -7;
  static const double capAngle = -9 * math.pi / 180;

  static const track = Color(0x14FFFFFF);
  static const progress = Color(0xFF8B85FF);
  static const inner = Color(0x0AFFFFFF);

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: box,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size.square(box),
            painter: _RingPainter(fraction.clamp(0, 1)),
          ),
          Positioned(
            left: (box - capSize.width) / 2,
            top: capCentreY - capSize.height / 2,
            child: Transform.rotate(
              angle: capAngle,
              child: Container(
                width: capSize.width,
                height: capSize.height,
                decoration: BoxDecoration(
                  color: context.colors.cap,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(26),
                    topRight: Radius.circular(26),
                    bottomRight: Radius.circular(10),
                    bottomLeft: Radius.circular(10),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x40000000),
                      offset: Offset(0, 8),
                      blurRadius: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox.square(
            dimension: innerDiameter,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: inner,
                shape: BoxShape.circle,
              ),
              child: Center(child: child),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.fraction);

  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    const radius = (SessionRing.ringDiameter - SessionRing.stroke) / 2;
    final rect = Rect.fromCircle(center: centre, radius: radius);
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = SessionRing.stroke
        ..color = SessionRing.track,
    );
    if (fraction <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * fraction,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = SessionRing.stroke
        ..strokeCap = StrokeCap.round
        ..color = SessionRing.progress,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.fraction != fraction;
}
