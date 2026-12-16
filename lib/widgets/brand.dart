import 'dart:math' as math;

import 'package:flutter/material.dart';

const gold = Color(0xFFFFB21A);
const cyan = Color(0xFF53E6FF);

class BrandSurface extends StatelessWidget {
  const BrandSurface({super.key, required this.child, this.phase = 0});
  final Widget child;
  final double phase;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF06143D), Color(0xFF073F8C), Color(0xFF071B49)],
      ),
    ),
    child: ClipRect(
      child: CustomPaint(painter: _FinFloussiBackdrop(phase), child: child),
    ),
  );
}

AppBar brandBar(BuildContext context, String title, {List<Widget>? actions}) {
  final back = Navigator.canPop(context);
  return AppBar(
    toolbarHeight: 68,
    actions: actions,
    flexibleSpace: const BrandSurface(child: SizedBox.expand()),
    leading: back
        ? null
        : Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Image.asset(
              'assets/finfloussi_icon.png',
              cacheWidth: 144,
              excludeFromSemantics: true,
            ),
          ),
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!back && MediaQuery.textScalerOf(context).scale(14) < 20)
          const Text(
            'FinFloussi',
            style: TextStyle(
              color: cyan,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
        FittedBox(fit: BoxFit.scaleDown, child: Text(title)),
      ],
    ),
  );
}

EdgeInsets pageInsets(BuildContext context, {double bottom = 24}) {
  final side = math.max(16.0, (MediaQuery.sizeOf(context).width - 760) / 2);
  return EdgeInsets.fromLTRB(side, 16, side, bottom);
}

class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 360),
      tween: Tween(begin: 0, end: 1),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, t, content) => Opacity(
        opacity: .45 + .55 * t,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - t)),
          child: content,
        ),
      ),
    );
  }
}

class _FinFloussiBackdrop extends CustomPainter {
  final double phase;
  const _FinFloussiBackdrop(this.phase);

  @override
  void paint(Canvas canvas, Size size) {
    final blobs = [
      (Offset(.12, .18), .35, const Color(0xFF08D9F5)),
      (Offset(.88, .78), .42, const Color(0xFF174DFF)),
      (Offset(.82, .16), .22, const Color(0xFFFFA51F)),
    ];
    for (var i = 0; i < blobs.length; i++) {
      final (origin, radius, color) = blobs[i];
      final angle = phase * math.pi * 2 + i * 2.1;
      final center = Offset(
        (origin.dx + math.cos(angle) * .045) * size.width,
        (origin.dy + math.sin(angle) * .055) * size.height,
      );
      final paint = Paint()
        ..shader =
            RadialGradient(
              colors: [
                color.withValues(alpha: .24),
                color.withValues(alpha: 0),
              ],
            ).createShader(
              Rect.fromCircle(center: center, radius: size.width * radius),
            );
      canvas.drawCircle(center, size.width * radius, paint);
    }
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: .045)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final offset = phase * 45;
    for (var i = -2; i < size.width / 76 + 3; i++) {
      final x = (i * 76.0 + offset) % (size.width + 90) - 45;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x - size.height * .28, size.height),
        linePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FinFloussiBackdrop oldDelegate) =>
      oldDelegate.phase != phase;
}
