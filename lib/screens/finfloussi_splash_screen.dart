import '../language.dart';
import '../widgets/brand.dart';
import '../theme/app_motion.dart';

import 'package:flutter/material.dart';

class FinFloussiSplashScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const FinFloussiSplashScreen({super.key, required this.onFinished});

  @override
  State<FinFloussiSplashScreen> createState() => _FinFloussiSplashScreenState();
}

class _FinFloussiSplashScreenState extends State<FinFloussiSplashScreen>
    with SingleTickerProviderStateMixin {
  late final _intro = AnimationController(
    vsync: this,
    duration: AppMotion.emphasis,
  );
  bool _finished = false;

  void _finish() {
    if (!mounted || _finished) return;
    _finished = true;
    widget.onFinished();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _intro.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
    } else if (_intro.isDismissed && !_intro.isAnimating) {
      _intro.forward().then((_) => _finish());
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BrandSurface(
        child: Center(
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: FadeTransition(
                opacity: _intro.drive(CurveTween(curve: AppMotion.enter)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 206,
                      height: 206,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: .08),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .2),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF00D7FF)
                                .withValues(alpha: .24),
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
                      context.tr('Vos finances, en toute clarté'),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .76),
                        fontSize: 15,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
