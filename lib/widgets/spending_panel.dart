import '../language.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/budget_calc.dart';
import '../utils/formatters.dart';
import 'brand.dart';
import '../theme/app_motion.dart';

class SpendingPanel extends StatelessWidget {
  const SpendingPanel({
    super.key,
    required this.total,
    this.budget,
    this.categories = const [],
  });
  final double total;
  final BudgetInfo? budget;
  final List<(Color, double)> categories;

  @override
  Widget build(BuildContext context) {
    final info = budget;
    final ratio = info?.ratio;
    final segments = ratio == null
        ? categories
        : [
            (
              info!.isExceeded ? const Color(0xFFFF9385) : cyan,
              ratio.clamp(0.0, 1.0),
            ),
          ];
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF132A71).withValues(alpha: .12),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: BrandSurface(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: LayoutBuilder(
              builder: (context, bounds) {
                final compact =
                    bounds.maxWidth <
                    MediaQuery.textScalerOf(context).scale(280);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                info == null
                                    ? context.tr('Total général')
                                    : context.tr('Total dépensé'),
                                style: const TextStyle(
                                  color: Color(0xFFBFE8FF),
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Reveal(
                                key: ValueKey(total),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    formatMad(total),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 34,
                                      height: 1.12,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -.8,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!compact) ...[
                          const SizedBox(width: 12),
                          TweenAnimationBuilder<double>(
                            key: ValueKey((
                              total,
                              ratio,
                              Object.hashAll(categories),
                            )),
                            tween: Tween(begin: 0, end: 1),
                            duration: AppMotion.duration(
                              context,
                              AppMotion.chart,
                            ),
                            curve: Curves.easeOutCubic,
                            builder: (_, t, child) => CustomPaint(
                              painter: _Ring(segments, t),
                              child: child,
                            ),
                            child: SizedBox.square(
                              dimension: 72,
                              child: Icon(
                                info == null
                                    ? Icons.pie_chart_outline_rounded
                                    : Icons.account_balance_wallet_outlined,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (info != null) ...[
                      const Divider(color: Color(0x40FFFFFF), height: 32),
                      Wrap(
                        spacing: 20,
                        runSpacing: 12,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          _metric(
                            context,
                            context.tr('Budget mensuel'),
                            info.limit,
                            Colors.white,
                          ),
                          _metric(
                            context,
                            context.tr('Budget restant'),
                            info.remaining,
                            info.isExceeded
                                ? const Color(0xFFFFB7A9)
                                : const Color(0xFF88F4DB),
                          ),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _metric(
    BuildContext context,
    String label,
    double? amount,
    Color color,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        style: const TextStyle(color: Color(0xFFD2E6FF), fontSize: 13),
      ),
      const SizedBox(height: 4),
      Text(
        amount == null ? context.tr('Non défini') : formatMad(amount),
        style: TextStyle(
          color: color,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class _Ring extends CustomPainter {
  const _Ring(this.segments, this.progress);
  final List<(Color, double)> segments;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(4);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..color = const Color(0x38FFFFFF);
    canvas.drawOval(rect, stroke);
    var start = -math.pi / 2;
    for (final (color, share) in segments) {
      final sweep = share * (2 * math.pi) * progress;
      canvas.drawArc(rect, start, sweep, false, stroke..color = color);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_Ring old) =>
      old.progress != progress || old.segments != segments;
}
