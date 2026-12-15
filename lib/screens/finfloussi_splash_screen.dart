import 'dart:math' as math;

import 'package:flutter/material.dart';

class FinFloussiSplashScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const FinFloussiSplashScreen({super.key, required this.onFinished});

  @override
  State<FinFloussiSplashScreen> createState() => _FinFloussiSplashScreenState();
}

class _FinFloussiSplashScreenState extends State<FinFloussiSplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  )..repeat();
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 3200), () {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _ambient.dispose();
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedBuilder(
        animation: Listenable.merge([_ambient, _intro]),
        builder: (context, _) => Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF06143D), Color(0xFF073F8C), Color(0xFF071B49)],
                ),
              ),
            ),
            CustomPaint(painter: _FinFloussiBackdrop(_ambient.value)),
            Center(
              child: FadeTransition(
                opacity: CurvedAnimation(parent: _intro, curve: Curves.easeOut),
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, .12),
                    end: Offset.zero,
                  ).animate(CurvedAnimation(parent: _intro, curve: Curves.easeOutBack)),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 206,
                        height: 206,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: .08),
                          border: Border.all(color: Colors.white.withValues(alpha: .2)),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF00D7FF).withValues(alpha: .24),
                              blurRadius: 55,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(17),
                        child: Image.asset('assets/finfloussi_icon.png'),
                      ),
                      const SizedBox(height: 28),
                      const Text(
                        'FinFloussi',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 38,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .5,
                        ),
                      ),
                      const SizedBox(height: 9),
                      Text(
                        'Vos finances, en toute clarté',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: .76),
                          fontSize: 15,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 34),
                      SizedBox(
                        width: 76,
                        child: LinearProgressIndicator(
                          value: null,
                          minHeight: 3,
                          borderRadius: BorderRadius.circular(8),
                          backgroundColor: Colors.white.withValues(alpha: .16),
                          color: const Color(0xFFFFB21A),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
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
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: .24), color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: center, radius: size.width * radius));
      canvas.drawCircle(center, size.width * radius, paint);
    }
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: .045)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final offset = phase * 45;
    for (var i = -2; i < 12; i++) {
      final x = (i * 76.0 + offset) % (size.width + 90) - 45;
      canvas.drawLine(Offset(x, 0), Offset(x - size.height * .28, size.height), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _FinFloussiBackdrop oldDelegate) =>
      oldDelegate.phase != phase;
}
