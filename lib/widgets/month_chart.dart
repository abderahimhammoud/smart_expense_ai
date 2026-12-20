import '../language.dart';

import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/expense.dart';
import '../services/statistics_period.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Garde le point d'entrée mensuel pour les vues qui fournissent une liste.
class MonthChart extends StatelessWidget {
  const MonthChart({super.key, required this.expenses});
  final List<Expense> expenses;
  @override
  Widget build(BuildContext context) {
    if (expenses.isEmpty) return const SizedBox.shrink();
    final period = StatisticsPeriod.calendar(
      PeriodKind.month,
      expenses.first.date,
    );
    return ExpenseTrendChart(
      stats: PeriodStats(period, expenses, DateTime.now()),
    );
  }
}

class ExpenseTrendChart extends StatefulWidget {
  const ExpenseTrendChart({super.key, required this.stats});
  final PeriodStats stats;
  @override
  State<ExpenseTrendChart> createState() => _ExpenseTrendChartState();
}

class _ExpenseTrendChartState extends State<ExpenseTrendChart> {
  int? selected;
  bool bars = false;
  @override
  void didUpdateWidget(ExpenseTrendChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    final a = oldWidget.stats.period, b = widget.stats.period;
    if (a.start != b.start || a.end != b.end || a.kind != b.kind) {
      selected = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.stats.points;
    final peak = points.map((p) => p.amount).reduce(math.max);
    final index = selected ?? points.indexWhere((p) => p.amount == peak);
    final point = points[index];
    String amount(TrendPoint p) =>
        p.upcoming ? context.tr('À venir') : formatMad(p.amount);
    final theme = Theme.of(context), colors = theme.colorScheme;
    final duration = AppMotion.duration(context);
    final chartDuration = AppMotion.duration(context, AppMotion.chart);
    final top = peak == 0 ? 1.0 : (peak * 110).ceilToDouble() / 100;
    final grid = FlGridData(
      drawVerticalLine: false,
      horizontalInterval: top / 4,
      getDrawingHorizontalLine: (_) =>
          FlLine(color: colors.outlineVariant, strokeWidth: 1),
    );
    const titles = FlTitlesData(show: false);
    final border = FlBorderData(show: false);
    final unit = switch (widget.stats.period.kind) {
      PeriodKind.month => context.tr('Jours du mois · tranches de 7 jours'),
      PeriodKind.year => context.tr('Mois · de janvier à décembre'),
      PeriodKind.week => context.tr('Jours de la semaine'),
      PeriodKind.custom => context.tr('Intervalles de la période'),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  context.tr('Évolution'),
                  style: theme.textTheme.titleLarge,
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final mode in [false, true])
                      IconButton.filledTonal(
                        tooltip: mode
                            ? context.tr('Histogramme')
                            : context.tr('Courbe'),
                        isSelected: bars == mode,
                        style: IconButton.styleFrom(
                          backgroundColor: bars == mode
                              ? colors.primary
                              : colors.surfaceContainerHighest,
                          foregroundColor: bars == mode
                              ? colors.onPrimary
                              : colors.onSurface,
                        ),
                        onPressed: () => setState(() => bars = mode),
                        icon: Icon(
                          mode
                              ? Icons.bar_chart_rounded
                              : Icons.show_chart_rounded,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            Text(unit, style: theme.textTheme.bodySmall),
            const SizedBox(height: kSpace12),
            Semantics(
              liveRegion: true,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: kSpace8,
                children: [
                  Text(context.month(point.detail)),
                  Text(amount(point), style: theme.textTheme.titleMedium),
                ],
              ),
            ),
            const SizedBox(height: kSpace12),
            Text(
              fillMessage(context.tr('Échelle de 0 à {0}'), [formatMad(top)]),
              style: theme.textTheme.bodySmall,
            ),
            LayoutBuilder(
              builder: (context, box) {
                final minCell = MediaQuery.textScalerOf(
                  context,
                ).scale(widget.stats.period.kind == PeriodKind.month ? 46 : 32);
                final width = math.max(
                  box.maxWidth,
                  points.length.toDouble() * math.max(48.0, minCell),
                );
                final cell = width / points.length;
                final chart = bars
                    ? BarChart(
                        BarChartData(
                          minY: 0,
                          maxY: top,
                          gridData: grid,
                          titlesData: titles,
                          borderData: border,
                          alignment: BarChartAlignment.spaceAround,
                          barTouchData: BarTouchData(enabled: false),
                          barGroups: [
                            for (final (i, p) in points.indexed)
                              BarChartGroupData(
                                x: i,
                                barRods: [
                                  BarChartRodData(
                                    toY: p.amount,
                                    width: math.min(32, cell * .5),
                                    color: i == index
                                        ? colors.primary
                                        : colors.onSurfaceVariant,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(6),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                        duration: chartDuration,
                        curve: AppMotion.change,
                      )
                    : LineChart(
                        LineChartData(
                          minX: -.5,
                          maxX: points.length - .5,
                          minY: 0,
                          maxY: top,
                          gridData: grid,
                          titlesData: titles,
                          borderData: border,
                          lineTouchData: LineTouchData(enabled: false),
                          lineBarsData: [
                            LineChartBarData(
                              spots: [
                                for (final (i, p) in points.indexed)
                                  if (!p.upcoming)
                                    FlSpot(i.toDouble(), p.amount),
                              ],
                              isCurved: false,
                              barWidth: 3,
                              color: colors.primary,
                              belowBarData: BarAreaData(
                                show: true,
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    colors.secondary.withValues(alpha: .55),
                                    colors.secondary.withValues(alpha: .04),
                                  ],
                                ),
                              ),
                              dotData: FlDotData(
                                getDotPainter: (spot, percent, bar, i) =>
                                    FlDotCirclePainter(
                                      radius: i == index ? 6 : 3,
                                      color: i == index
                                          ? colors.secondary
                                          : colors.surface,
                                      strokeWidth: 2,
                                      strokeColor: colors.primary,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        duration: chartDuration,
                        curve: AppMotion.change,
                      );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (width > box.maxWidth)
                      Text(
                        context.tr('Faire défiler horizontalement →'),
                        style: theme.textTheme.bodySmall,
                      ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: width,
                        child: Stack(
                          children: [
                            Positioned(
                              top: 8,
                              left: 0,
                              right: 0,
                              height: 146,
                              child: ExcludeSemantics(
                                child: AnimatedSwitcher(
                                  key: ValueKey(AppMotion.reduced(context)),
                                  switchInCurve: AppMotion.enter,
                                  duration: duration,
                                  child: chart,
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                for (final (i, p) in points.indexed)
                                  Expanded(
                                    child: Semantics(
                                      button: true,
                                      selected: index == i,
                                      label:
                                          '${context.month(p.detail)}, ${amount(p)}',
                                      child: Tooltip(
                                        message:
                                            '${context.month(p.detail)} · ${amount(p)}',
                                        excludeFromSemantics: true,
                                        child: InkWell(
                                          onTap: () =>
                                              setState(() => selected = i),
                                          borderRadius: AppRadii.small,
                                          child: Column(
                                            children: [
                                              const SizedBox(height: 164),
                                              AnimatedContainer(
                                                curve: AppMotion.enter,
                                                duration: duration,
                                                alignment: Alignment.center,
                                                constraints:
                                                    const BoxConstraints(
                                                      minHeight: 40,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: index == i
                                                      ? colors.secondary
                                                      : Colors.transparent,
                                                  borderRadius: AppRadii.small,
                                                ),
                                                child: Text(
                                                  p.label,
                                                  style: theme
                                                      .textTheme
                                                      .labelSmall
                                                      ?.copyWith(
                                                        color: index == i
                                                            ? colors.onSecondary
                                                            : colors.onSurface,
                                                      ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
