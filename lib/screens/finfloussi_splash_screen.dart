import '../widgets/brand.dart';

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
  );
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ambient.stop();
      _intro.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onFinished();
      });
    } else if (!_ambient.isAnimating) {
      _ambient.repeat();
      _intro.forward();
      Future<void>.delayed(const Duration(milliseconds: 3200), () {
        if (mounted) widget.onFinished();
      });
    }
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
            BrandSurface(phase: _ambient.value, child: const SizedBox.expand()),
            Center(
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: FadeTransition(
                    opacity: CurvedAnimation(
                      parent: _intro,
                      curve: Curves.easeOut,
                    ),
                    child: SlideTransition(
                      position:
                          Tween<Offset>(
                            begin: const Offset(0, .12),
                            end: Offset.zero,
                          ).animate(
                            CurvedAnimation(
                              parent: _intro,
                              curve: Curves.easeOutBack,
                            ),
                          ),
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
                              value: MediaQuery.disableAnimationsOf(context)
                                  ? 1
                                  : null,
                              minHeight: 3,
                              borderRadius: BorderRadius.circular(8),
                              backgroundColor: Colors.white.withValues(
                                alpha: .16,
                              ),
                              color: gold,
                            ),
                          ),
                        ],
                      ),
                    ),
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
