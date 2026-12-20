import '../language.dart';

import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';
import '../theme/category_style.dart';
import '../utils/formatters.dart';
import 'empty_state.dart';

class ExpenseDonutChart extends StatefulWidget {
  const ExpenseDonutChart({
    super.key,
    required this.categories,
    required this.total,
    this.showProgress = false,
    this.categoryAction,
  });
  final List<MapEntry<String, double>> categories;
  final double total;
  final bool showProgress;
  final Widget Function(MapEntry<String, double> category)? categoryAction;

  @override
  State<ExpenseDonutChart> createState() => _ExpenseDonutChartState();
}

class _ExpenseDonutChartState extends State<ExpenseDonutChart> {
  String? _selected;
  final _percent = NumberFormat('0.##', 'fr');

  @override
  void didUpdateWidget(ExpenseDonutChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.categories.any((e) => e.key == _selected && e.value > 0)) {
      _selected = null;
    }
  }

  void _toggle(String name) =>
      setState(() => _selected = _selected == name ? null : name);

  @override
  Widget build(BuildContext context) {
    final entries = widget.categories
        .where((e) => e.value > 0 && e.value.isFinite)
        .toList();
    final total = widget.total;
    if (entries.isEmpty || total <= 0 || !total.isFinite) {
      return Card(
        child: EmptyState(
          icon: Icons.pie_chart_outline,
          message: context.tr('Aucune dépense pour ce mois.'),
        ),
      );
    }
    final active = entries.where((e) => e.key == _selected).firstOrNull;
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    String share(double amount) => '${_percent.format(amount / total * 100)} %';
    final value = formatMad(active?.value ?? total);
    final title = active == null ? context.tr('Total') : share(active.value);

    Widget ring(double size) {
      final radius = size * .345;
      return SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ExcludeSemantics(
              child: PieChart(
                PieChartData(
                  startDegreeOffset: 270,
                  sectionsSpace: entries.length > 1 ? 3 : 0,
                  centerSpaceRadius: radius,
                  centerSpaceColor: colors.surface,
                  pieTouchData: PieTouchData(
                    touchCallback: (event, response) {
                      if (event is! FlTapUpEvent) return;
                      final index =
                          response?.touchedSection?.touchedSectionIndex ?? -1;
                      if (index >= 0 && index < entries.length) {
                        _toggle(entries[index].key);
                      }
                    },
                  ),
                  sections: [
                    for (final entry in entries)
                      PieChartSectionData(
                        value: entry.value,
                        color: categoryBackgroundColor(entry.key),
                        showTitle: false,
                        radius: size * (active?.key == entry.key ? .15 : .112),
                      ),
                  ],
                ),
                key: ValueKey(AppMotion.reduced(context)),
                duration: AppMotion.duration(context, AppMotion.chart),
                curve: AppMotion.change,
              ),
            ),
            IgnorePointer(
              child: Semantics(
                container: true,
                liveRegion: true,
                label: active == null
                    ? '${context.tr("Total dépensé")}, $value'
                    : '${context.tr(active.key)}, $value, $title',
                excludeSemantics: true,
                child: SizedBox(
                  width: radius * 1.7,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      children: [
                        Text(
                          title,
                          style: text.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        Text(value, style: text.titleLarge),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final legend = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in entries)
          Semantics(
            selected: entry.key == _selected,
            button: true,
            child: InkWell(
              borderRadius: AppRadii.medium,
              onTap: () => _toggle(entry.key),
              child: AnimatedContainer(
                curve: AppMotion.enter,
                duration: AppMotion.duration(context),
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(
                  vertical: kSpace8,
                  horizontal: kSpace4,
                ),
                decoration: BoxDecoration(
                  color: entry.key == _selected
                      ? categoryBackgroundColor(entry.key).withValues(
                          alpha: colors.brightness == Brightness.dark
                              ? .09
                              : .18,
                        )
                      : AppColors.transparent,
                  borderRadius: AppRadii.medium,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: categoryBackgroundColor(entry.key),
                      child: Icon(
                        categoryIcon(entry.key),
                        size: 18,
                        color: categoryForegroundColor,
                      ),
                    ),
                    const SizedBox(width: kSpace8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: kSpace8,
                            children: [
                              Text(
                                context.tr(entry.key),
                                style: text.titleSmall,
                              ),
                              Text(
                                '${formatMad(entry.value)} · ${share(entry.value)}',
                                style: text.bodySmall,
                              ),
                            ],
                          ),
                          if (widget.showProgress) ...[
                            const SizedBox(height: kSpace8),
                            TweenAnimationBuilder<double>(
                              curve: AppMotion.enter,
                              duration: AppMotion.duration(
                                context,
                                AppMotion.progress,
                              ),
                              tween: Tween(
                                begin: 0,
                                end: (entry.value / total).clamp(0.0, 1.0),
                              ),
                              builder: (_, value, _) => LinearProgressIndicator(
                                value: AppMotion.reduced(context)
                                    ? (entry.value / total).clamp(0.0, 1.0)
                                    : value,
                                minHeight: 7,
                                borderRadius: AppRadii.small,
                                color: colors.brightness == Brightness.dark
                                    ? categoryBackgroundColor(entry.key)
                                    : categoryColor(entry.key),
                                backgroundColor: colors.surfaceContainerHighest,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (entry.key == _selected)
                      const Icon(Icons.check_rounded, size: 18),
                  ],
                ),
              ),
            ),
          ),
        if (active != null)
          TextButton(
            onPressed: () => _toggle(active.key),
            child: Text(context.tr('Afficher le total')),
          ),
      ],
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, bounds) {
                if (bounds.maxWidth >=
                    MediaQuery.textScalerOf(context).scale(480)) {
                  return Row(
                    children: [
                      ring(bounds.maxWidth >= 550 ? 212 : 176),
                      const SizedBox(width: kSpace20),
                      Expanded(child: legend),
                    ],
                  );
                }
                return Column(
                  children: [
                    ring(math.min(208, bounds.maxWidth)),
                    const SizedBox(height: kSpace8),
                    legend,
                  ],
                );
              },
            ),
            if (widget.categoryAction != null) ...[
              const Divider(height: kSpace32),
              widget.categoryAction!(active ?? entries.first),
            ],
          ],
        ),
      ),
    );
  }
}
