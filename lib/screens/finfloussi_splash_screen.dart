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
      body: ColoredBox(
        color: const Color(0xFFF7F7F7),
        child: Center(
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: FadeTransition(
                opacity: _intro.drive(CurveTween(curve: AppMotion.enter)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const FinFloussiArtwork(size: 206),
                    const SizedBox(height: 22),
                    const Text(
                      'FinFloussi',
                      style: TextStyle(
                        color: Color(0xFF161616),
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .5,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      context.tr('Vos finances, en toute clarté'),
                      style: const TextStyle(
                        color: Color(0xFF484848),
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
