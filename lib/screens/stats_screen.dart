import '../language.dart';
import '../widgets/financial_overview_card.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/expense_provider.dart';
import '../providers/budget_provider.dart';
import '../services/budget_calc.dart';
import '../services/projection.dart';
import '../services/monthly_insights.dart';
import 'insights_screen.dart';
import '../services/statistics_period.dart';
import '../services/stats_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/brand.dart';
import '../widgets/empty_state.dart';
import '../widgets/expense_donut_chart.dart';
import '../widgets/month_chart.dart';
import '../widgets/period_comparison_card.dart';
import '../widgets/statistics_period_selector.dart';
import '../widgets/statistics_summary_card.dart';
import '../widgets/spending_report.dart';
import 'expenses_screen.dart';
import 'expenses_form_screen.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, this.initialMonth});
  final DateTime? initialMonth;
  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

enum _Section {
  overview('Aperçu'),
  trends('Tendances'),
  compare('Comparer');

  const _Section(this.label);
  final String label;
}

class _StatsScreenState extends State<StatsScreen> {
  late StatisticsPeriod period = StatisticsPeriod.calendar(
    PeriodKind.month,
    widget.initialMonth ?? DateTime.now(),
  );
  StatisticsPeriod? reference;
  _Section section = _Section.overview;

  @override
  Widget build(BuildContext context) {
    if (context.watch<BudgetVisibility?>()?.hidden == true) {
      return HiddenAmountsScreen(context.tr('Statistiques'));
    }
    final today = DateTime.now();
    final all = context.watch<ExpenseProvider>().all;
    final budgets = context.watch<BudgetProvider?>();
    final current = PeriodStats(period, all, today);
    final previous = PeriodStats(period.shift(-1), all, today);
    final a = reference == null
        ? previous
        : PeriodStats(reference!, all, today);
    final rows = StatsService.comparePeriods(a.expenses, current.expenses)
      ..sort(
        (x, y) => math
            .max(y.amountA, y.amountB)
            .compareTo(math.max(x.amountA, x.amountB)),
      );
    final monthly = period.kind == PeriodKind.month;
    final key = monthKey(period.start);
    final budget = monthly && budgets != null
        ? budgets.infoFor(key, current.total)
        : BudgetCalc.calculate(limit: null, spent: current.total);
    final projection = monthly && key == monthKey(today)
        ? projectedEndOfMonth(spent: current.total, today: today, monthKey: key)
        : null;
    final theme = Theme.of(context);
    final includesToday =
        !period.start.isAfter(today) &&
        !period.end.isBefore(DateUtils.dateOnly(today));
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatisticsSummaryCard(
          stats: current,
          previous: a,
          monthlyLimit: budget.limit,
        ),
        const SizedBox(height: kSpace16),
        if (section == _Section.compare) ...[
          PeriodComparisonCard(
            a: a,
            b: current,
            rows: rows,
            changeA: (p) => setState(() => reference = p),
            changeB: (p) => setState(() {
              reference = a.period;
              period = p;
            }),
          ),
          if (rows.isNotEmpty || budget.hasBudget) ...[
            const SizedBox(height: kSpace16),
            _Analysis(
              current: current,
              a: a,
              rows: rows,
              budget: budget,
              projection: projection,
            ),
          ],
        ] else if (current.expenses.isEmpty)
          Card(
            child: EmptyState(
              icon: Icons.bar_chart,
              message: all.isEmpty
                  ? context.tr('Aucune dépense enregistrée.')
                  : context.tr('Aucune dépense pour cette période.'),
              actionLabel: includesToday
                  ? context.tr('Ajouter une dépense')
                  : context.tr('Revenir à la période actuelle'),
              onAction: includesToday
                  ? () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const ExpensesFormScreen(),
                      ),
                    )
                  : () => setState(() {
                      reference = null;
                      period = StatisticsPeriod.calendar(
                        period.kind == PeriodKind.custom
                            ? PeriodKind.month
                            : period.kind,
                        today,
                      );
                    }),
            ),
          )
        else if (section == _Section.trends)
          ExpenseTrendChart(stats: current)
        else ...[
          if (monthly)
            InsightLink(
              insights: MonthlyInsights(
                all,
                period.start,
                today,
                budgets?.userId == context.read<ExpenseProvider>().userId
                    ? budgets?.categoryLimits(key) ?? const {}
                    : const {},
              ),
            ),
          const SizedBox(height: kSpace8),
          Text(
            '${context.tr('Dépenses par catégorie')} · ${current.categories.length}',
            style: theme.textTheme.titleLarge,
          ),
          Text(
            context.tr('Sélectionnez une catégorie pour simuler une économie.'),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: kSpace8),
          ExpenseDonutChart(
            key: ValueKey((period.start, period.end)),
            categories: current.categories,
            total: current.total,
            showProgress: true,
            categoryAction: (entry) => SavingsPreview(
              category: entry,
              onOpen: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ExpensesScreen(
                    initialRange: DateTimeRange(
                      start: current.period.start,
                      end: current.period.end,
                    ),
                    initialCategory: entry.key,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
    return Scaffold(
      appBar: brandBar(
        context,
        context.tr('Statistiques'),
        actions: [
          IconButton(
            tooltip: context.tr('Rapport de dépenses'),
            icon: const Icon(Icons.summarize_outlined),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              showDragHandle: true,
              sheetAnimationStyle: AppMotion.overlay(context),
              builder: (_) => SpendingReport(stats: current, budget: budget),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            kSpace16,
            kSpace8,
            kSpace16,
            kSpace32,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 840),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 540),
                      child: StatisticsPeriodSelector(
                        period: period,
                        onChanged: (p) => setState(() {
                          period = p;
                          reference = null;
                        }),
                      ),
                    ),
                  ),
                  const SizedBox(height: kSpace8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final stacked =
                          constraints.maxWidth <
                          MediaQuery.textScalerOf(context).scale(280);
                      final buttons = [
                        for (final item in _Section.values)
                          Semantics(
                            selected: section == item,
                            child: TextButton(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                foregroundColor: section == item
                                    ? theme.colorScheme.onPrimary
                                    : theme.colorScheme.onSurface,
                                backgroundColor: section == item
                                    ? theme.colorScheme.primary
                                    : null,
                              ),
                              onPressed: () => setState(() => section = item),
                              child: Text(
                                context.tr(item.label),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                      ];
                      return Material(
                        color: theme.colorScheme.surface,
                        borderRadius: AppRadii.card,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: stacked
                              ? Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: buttons,
                                )
                              : Row(
                                  children: [
                                    for (final button in buttons)
                                      Expanded(child: button),
                                  ],
                                ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: kSpace12),
                  content,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Analysis extends StatelessWidget {
  const _Analysis({
    required this.current,
    required this.a,
    required this.rows,
    required this.budget,
    required this.projection,
  });
  final PeriodStats current, a;
  final List<ComparisonRow> rows;
  final BudgetInfo budget;
  final double? projection;
  @override
  Widget build(BuildContext context) {
    final changes = rows.where((r) => r.delta != 0).toList()
      ..sort((x, y) => y.delta.abs().compareTo(x.delta.abs()));
    final main = current.categories.firstOrNull;
    final peak = current.peak;
    final notes = [
      if (main != null)
        '${context.tr('Premier poste')} · ${context.tr(main.key)} (${formatMad(main.value)}).',
      if (peak != null)
        '${context.tr('Pic du')} ${formatDate(peak.key)} · ${formatMad(peak.value)}.',
      if (rows.isNotEmpty)
        '${context.tr('De')} ${context.month(a.period.label)} ${context.tr('à')} ${context.month(current.period.label)} · ${signedMad(current.total - a.total)}.',
      if (rows.isNotEmpty && changes.isEmpty)
        context.tr('Vos dépenses sont stables entre ces deux périodes.'),
      for (final row in [
        changes.where((r) => r.delta > 0).firstOrNull,
        changes.where((r) => r.delta < 0).firstOrNull,
      ].nonNulls)
        if (row.amountA == 0)
          '${context.tr('Nouveau poste par rapport à A')} · ${context.tr(row.category)}, ${formatMad(row.amountB)}.'
        else
          '${context.tr(row.category)} · ${signedMad(row.delta)} (${changeLabel(row.amountB, row.amountA)}).',
      if (budget.hasBudget)
        '${context.tr('Budget de')} ${formatMad(budget.limit!)} · ${switch (budget.status) {
          BudgetStatus.exceeded => context.tr('dépassé'),
          BudgetStatus.warning => context.tr('80 à 100 % utilisés'),
          BudgetStatus.ok => context.tr('moins de 80 % utilisés'),
          BudgetStatus.none => "",
        }}.',
      if (projection != null)
        '${context.tr('Estimation en fin de mois au rythme actuel')} · ${formatMad(projection!)}.',
      if (projection != null &&
          budget.hasBudget &&
          !budget.isExceeded &&
          projection! > budget.limit!)
        context.tr(
          'Le rythme actuel pourrait entraîner un dépassement du budget.',
        ),
    ];
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.ai,
        borderRadius: AppRadii.card,
      ),
      child: Padding(
        padding: const EdgeInsets.all(kSpace20),
        child: DefaultTextStyle(
          style: Theme.of(context).textTheme.bodyMedium!
              .copyWith(color: AppColors.ink),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('Analyse automatique'),
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(color: AppColors.ink),
              ),
              for (final note in notes) ...[
                const SizedBox(height: kSpace12),
                Text(note),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
