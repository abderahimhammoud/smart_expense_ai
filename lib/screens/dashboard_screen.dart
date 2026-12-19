import '../language.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../coach/coach_screen.dart';
import '../providers/auth_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../services/projection.dart';
import '../services/stats_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/brand.dart';
import '../widgets/budget_alert_banner.dart';
import '../widgets/budget_progress_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/expense_donut_chart.dart';
import '../widgets/expense_tile.dart';
import '../widgets/financial_overview_card.dart';
import '../widgets/quick_actions.dart';
import '../widgets/section_header.dart';

/// Displays the monthly financial dashboard using live provider data.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    this.onSeeAll,
    this.onStats,
    this.onBudget,
    this.reserveFabSpace = false,
    this.today,
  });

  final bool reserveFabSpace;
  final VoidCallback? onSeeAll;
  final VoidCallback? onStats;
  final VoidCallback? onBudget;
  final DateTime? today;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // Conserver le masquage lors du passage à deux colonnes.
  final _overviewKey = GlobalKey();
  final _chartKey = GlobalKey();
  DateTime get _today => widget.today ?? DateTime.now();
  late DateTime _selected = DateTime(_today.year, _today.month);
  String get _month => monthKey(_selected);

  void _changeMonth(int offset) => setState(() {
    _selected = DateTime(_selected.year, _selected.month + offset);
  });

  @override
  Widget build(BuildContext context) {
    final name = context.select<AuthProvider?, String?>(
      (user) => user?.name?.trim(),
    );
    final expenses = context.watch<ExpenseProvider>();
    final entries = expenses.expensesOfMonth(_month);
    final total = StatsService.total(entries);
    final budget = context.watch<BudgetProvider>().infoFor(_month, total);
    final categories = StatsService.topCategories(entries, entries.length);
    final previous = expenses.expensesOfMonth(
      monthKey(DateTime(_selected.year, _selected.month - 1)),
    );
    final previousTotal = StatsService.total(previous);
    final projection = projectedEndOfMonth(
      spent: total,
      today: _today,
      monthKey: _month,
    );
    final recent = entries.toList()
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : a.id.compareTo(b.id);
      });
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= MediaQuery.textScalerOf(context).scale(920);
    final margin = wide
        ? ((width - 1080) / 2).clamp(kSpace24, double.infinity)
        : pageInsets(context).left;
    final overview = Reveal(
      duration: AppMotion.emphasis,
      child: FinancialOverviewCard(key: _overviewKey, info: budget),
    );
    final controls = Column(
      children: [
        Reveal(
          child: BudgetProgressCard(budgetInfo: budget, showAmounts: false),
        ),
        const SizedBox(height: kSpace8),
        QuickActions(
          onExpenses: widget.onSeeAll,
          onStats: widget.onStats,
          onBudget: _month == monthKey(_today) ? widget.onBudget : null,
        ),
      ],
    );
    final chart = Column(
      key: _chartKey,
      children: [
        SectionHeader(context.tr('Catégories principales')),
        ExpenseDonutChart(
          key: ValueKey(_month),
          categories: categories,
          total: total,
        ),
      ],
    );
    final insights = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(context.tr('Analyse automatique')),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(kSpace16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (categories.isEmpty)
                  Text(
                    context.tr(
                      'Ajoutez une dépense pour consulter votre analyse.',
                    ),
                  )
                else ...[
                  Row(
                    children: [
                      const Icon(Icons.insights_rounded),
                      const SizedBox(width: kSpace8),
                      Expanded(
                        child: Text(
                          context.tr('Premier poste de dépenses'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: kSpace8),
                  Text(
                    '${context.tr(categories.first.key)} · ${formatMad(categories.first.value)}',
                  ),
                  if (previous.isNotEmpty) ...[
                    const Divider(height: kSpace24),
                    Text(
                      '${context.tr('Mois précédent')} · ${formatMad(previousTotal)}',
                    ),
                    Text(
                      '${context.tr('Écart')} · ${formatMad(total - previousTotal)}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ],
                if (projection != null)
                  _buildProjectionCard(projection, budget.limit),
              ],
            ),
          ),
        ),
        BudgetAlertBanner(budgetInfo: budget),
        CoachCard(month: _month),
      ],
    );

    return Scaffold(
      appBar: brandBar(
        context,
        name == null || name.isEmpty
            ? context.tr('Tableau de bord')
            : '${context.tr('Bonjour')}, $name',
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(margin, kSpace8, margin, kSpace24),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildMonthSelector(context),
              const SizedBox(height: kSpace12),
              if (wide) ...[
                _columns(overview, controls),
                _columns(chart, insights),
              ] else ...[
                overview,
                controls,
                chart,
                insights,
              ],
              const SizedBox(height: kSpace16),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      context.tr('Dernières dépenses'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  if (recent.isNotEmpty && widget.onSeeAll != null)
                    Tooltip(
                      message: context.tr('Voir toutes les dépenses'),
                      child: TextButton.icon(
                        onPressed: widget.onSeeAll,
                        icon: const Icon(Icons.chevron_right),
                        iconAlignment: IconAlignment.end,
                        label: Text(context.tr('Voir tout')),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: kSpace8),
              if (recent.isEmpty)
                Card(
                  child: EmptyState(
                    icon: Icons.receipt_long,
                    message: context.tr('Aucune dépense pour ce mois.'),
                  ),
                )
              else
                for (final expense in recent.take(5))
                  Reveal(
                    key: ValueKey(expense.id),
                    child: ExpenseTile(expense: expense, pastel: true),
                  ),
              if (widget.reserveFabSpace) const SizedBox(height: 96),
            ],
          ),
        ],
      ),
    );
  }

  Widget _columns(Widget left, Widget right) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: left),
      const SizedBox(width: kSpace20),
      Expanded(child: right),
    ],
  );

  Widget _buildMonthSelector(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Material(
          color: theme.colorScheme.surface,
          shape: StadiumBorder(
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: context.tr('Mois précédent'),
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _changeMonth(-1),
              ),
              Expanded(
                child: Reveal(
                  key: ValueKey(_month),
                  duration: AppMotion.fast,
                  child: Text(
                    context.month(monthLabel(_month)),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ),
              IconButton(
                tooltip: context.tr('Mois suivant'),
                icon: const Icon(Icons.chevron_right),
                onPressed: () => _changeMonth(1),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProjectionCard(double projection, double? limit) {
    final colors = Theme.of(context).colorScheme;
    final warning = limit != null && projection > limit;
    final color = warning ? colors.budgetWarning : colors.onSurfaceVariant;
    final description = warning
        ? context.tr('Risque de dépassement du budget')
        : context.tr('Projection de fin de mois');
    final style = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(top: kSpace12),
      child: Row(
        children: [
          Tooltip(
            message: description,
            excludeFromSemantics: true,
            child: Icon(
              warning ? Icons.warning_amber_rounded : Icons.trending_up,
              semanticLabel: description,
              color: color,
            ),
          ),
          const SizedBox(width: kSpace16),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: context.tr('À ce rythme : ')),
                  TextSpan(
                    text: formatMad(projection),
                    style: style.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: warning ? colors.error : colors.budgetPrimary,
                    ),
                  ),
                  TextSpan(text: context.tr(' à la fin du mois')),
                ],
              ),
              style: style.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
