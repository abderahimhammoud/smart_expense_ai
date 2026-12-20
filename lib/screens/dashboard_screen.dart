import '../language.dart';
import 'recurring_screen.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../coach/coach_screen.dart';
import 'settings_screen.dart';
import '../coach/provider.dart';
import '../photo_expense/photo_provider.dart';
import '../photo_expense/photo_screen.dart';
import '../routes.dart';
import '../services/cloud_session.dart';
import 'cloud_card.dart';
import '../providers/auth_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../services/projection.dart';
import '../services/stats_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/brand.dart';
import '../widgets/budget_alert_banner.dart';
import '../widgets/category_limits.dart';
import '../widgets/empty_state.dart';
import '../widgets/expense_tile.dart';
import '../widgets/financial_overview_card.dart';
import '../widgets/quick_actions.dart';

class _FirstSteps extends StatelessWidget {
  const _FirstSteps({
    required this.limit,
    required this.onBudget,
    required this.onDismiss,
  });

  final double? limit;
  final VoidCallback onBudget;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasBudget = limit != null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(kSpace20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('Premiers pas'),
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                const SizedBox(width: kSpace8),
                Text(
                  hasBudget ? '1 / 2' : '0 / 2',
                  style: theme.textTheme.labelLarge,
                ),
              ],
            ),
            const SizedBox(height: kSpace8),
            Text(
              context.tr(
                hasBudget
                    ? 'Ajoutez une dépense pour voir combien il vous reste.'
                    : 'Fixez une limite pour ce mois ou commencez par une dépense.',
              ),
            ),
            const SizedBox(height: kSpace20),
            if (limit != null)
              Text(
                '${context.tr("Budget mensuel")} · ${formatMad(limit!)}',
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
            OutlinedButton.icon(
              onPressed: onBudget,
              icon: Icon(
                hasBudget ? Icons.check_circle_outline : Icons.savings_outlined,
              ),
              label: Text(
                context.tr(
                  hasBudget ? 'Modifier le budget' : 'Définir le budget',
                ),
              ),
            ),
            const SizedBox(height: kSpace8),
            FilledButton.icon(
              onPressed: () => Navigator.pushNamed(context, Routes.form),
              icon: const Icon(Icons.add),
              label: Text(context.tr('Ajouter ma première dépense')),
            ),
            if (context.watch<PhotoExpenseProvider?>()?.scannerReady == true)
              TextButton.icon(
                onPressed: () => openScanner(context),
                icon: const Icon(Icons.document_scanner_outlined),
                label: Text(context.tr('Scanner un ticket')),
              ),
            const SizedBox(height: kSpace12),
            Text(
              context.tr('Ensuite, utilisez le bouton + en bas de l’écran.'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            TextButton(
              onPressed: onDismiss,
              child: Text(context.tr('Passer le guide')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Displays the monthly financial dashboard using live provider data.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    this.onMonthChanged,
    this.onStatistics,
    this.onSeeAll,
    this.onBudget,
    this.reserveFabSpace = false,
    this.today,
  });

  final bool reserveFabSpace;
  final ValueChanged<DateTime>? onMonthChanged;
  final ValueChanged<DateTime>? onStatistics;
  final ValueChanged<DateTime>? onSeeAll;
  final VoidCallback? onBudget;
  final DateTime? today;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _localHidden = false;
  bool? _savedView;
  String? _owner;
  bool _simple = false;
  bool _guideVisible = false;

  Future<void> _loadPreferences(String owner) async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || owner != _owner) return;
    setState(() {
      _guideVisible = prefs.getBool('started:$owner') != true;
      _savedView = prefs.getBool('simpleDashboard:$owner');
      _simple = _savedView ?? false;
    });
  }

  Future<void> _selectView(String? owner, bool simple) async {
    if (!mounted || owner != _owner || simple == _simple) return;
    setState(() => _simple = _savedView = simple);
    if (owner == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (await prefs.setBool('simpleDashboard:$owner', simple)) return;
    } catch (_) {
      // Keep the selected view available for this session.
    }
    if (mounted && owner == _owner && simple == _simple) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('Impossible d’enregistrer la vue.'))),
      );
    }
  }

  Future<void> _finishGuide(String owner) async {
    if (!mounted || owner != _owner || !_guideVisible) return;
    setState(() => _guideVisible = false);
    final prefs = await SharedPreferences.getInstance();
    if (mounted && owner == _owner && _simple && _savedView == null) {
      await prefs.setBool('simpleDashboard:$owner', true);
    }
    await prefs.setBool('started:$owner', true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final owner = context.watch<ExpenseProvider>().userId;
    if (_owner == owner) return;
    _owner = owner;
    _savedView = null;
    _simple = false;
    _guideVisible = false;
    if (owner != null) _loadPreferences(owner);
  }

  DateTime get _today => widget.today ?? DateTime.now();
  late DateTime _selected = DateTime(_today.year, _today.month);
  late String _lastMonth = monthKey(_today);
  String get _month => monthKey(_selected);

  void _changeMonth(int offset) => setState(() {
    _selected = DateTime(_selected.year, _selected.month + offset);
    widget.onMonthChanged?.call(_selected);
  });

  @override
  Widget build(BuildContext context) {
    final name = context.select<AuthProvider?, String?>(
      (user) => user?.name?.trim(),
    );
    final expenses = context.watch<ExpenseProvider>();
    final budgets = context.watch<BudgetProvider>();
    final todayKey = monthKey(_today);
    if (_lastMonth != todayKey) {
      if (_month == _lastMonth) _selected = DateTime(_today.year, _today.month);
      widget.onMonthChanged?.call(_selected);
      _lastMonth = todayKey;
    }
    final entries = expenses.expensesOfMonth(_month);
    final total = StatsService.total(entries);
    final budget = budgets.infoFor(_month, total);
    final current = _month == monthKey(_today);
    final owner = expenses.userId;
    final ready =
        _guideVisible &&
        owner != null &&
        budgets.userId == owner &&
        expenses.loaded &&
        budgets.loaded;
    final started =
        ready &&
        (expenses.all.isNotEmpty ||
            budgets.all.any((b) => b.month != monthKey(_today)));
    if (started) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _finishGuide(owner));
    }
    if (ready && !started && _savedView == null) {
      _simple = true;
    }
    final visibility = context.watch<BudgetVisibility?>();
    final hidden = visibility?.hidden ?? _localHidden;
    final guide =
        ready && !started && current && !hidden && widget.onBudget != null;

    final showInsights = !_simple && !hidden && !guide && entries.isNotEmpty;
    final previous = showInsights
        ? expenses.expensesOfMonth(
            monthKey(DateTime(_selected.year, _selected.month - 1)),
          )
        : null;
    final partial =
        current && _today.day < DateTime(_today.year, _today.month + 1, 0).day;
    final days = partial
        ? _today.day.clamp(1, DateTime(_today.year, _today.month, 0).day)
        : 31;
    final matched = previous?.where((e) => e.date.day <= days).toList();
    final previousTotal = matched == null ? 0.0 : StatsService.total(matched);
    final projection = showInsights
        ? projectedEndOfMonth(spent: total, today: _today, monthKey: _month)
        : null;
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
    final coach = context.watch<CoachProvider?>();
    final showToday =
        !_simple &&
        !hidden &&
        current &&
        coach?.sameProfile == true &&
        DateUtils.isSameDay(coach?.context.now, _today);
    final overview = Reveal(
      duration: AppMotion.emphasis,
      child: FinancialOverviewCard(
        simple: _simple,
        hidden: hidden,
        onToggle: visibility == null
            ? () => setState(() => _localHidden = !hidden)
            : () => visibility.toggle(context),
        info: budget,
        today: current ? _today : null,
      ),
    );
    final controls = hidden
        ? const SizedBox.shrink()
        : QuickActions(simple: _simple);
    final tip = showToday
        ? coach?.localizedTips(context.appLocale).firstOrNull
        : null;
    final difference =
        (current
            ? StatsService.total(
                entries.where((e) => e.date.day <= days).toList(),
              )
            : total) -
        previousTotal;
    final insights = Card(
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('Vos dépenses en bref'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (matched?.isNotEmpty == true) ...[
              const SizedBox(height: kSpace8),
              Text(
                difference == 0
                    ? context.tr('Autant que le mois dernier')
                    : fillMessage(
                        context.tr(
                          difference > 0
                              ? '{0} de plus que le mois dernier'
                              : '{0} de moins que le mois dernier',
                        ),
                        [formatMad(difference.abs())],
                      ),
              ),
            ],
            if (partial && matched?.isNotEmpty == true)
              Text(
                fillMessage(context.tr('Jours 1 à {0} · {1}'), [
                  days,
                  context.month(monthLabel(_month)),
                ]),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (projection != null)
              _buildProjectionCard(projection, budget.limit),
            if (widget.onStatistics != null)
              TextButton.icon(
                icon: const Icon(Icons.bar_chart_rounded),
                onPressed: () => widget.onStatistics!(_selected),
                label: Text(context.tr('Catégories et tendances')),
              ),
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: brandBar(
        context,
        name == null || name.isEmpty
            ? context.tr('Tableau de bord')
            : '${context.tr('Bonjour')}, $name',
        actions: [
          PopupMenuButton<bool>(
            tooltip: context.tr('Vue du tableau de bord'),
            icon: const Icon(Icons.tune_rounded),
            onSelected: (simple) => _selectView(owner, simple),
            itemBuilder: (context) => [
              for (final simple in [true, false])
                CheckedPopupMenuItem<bool>(
                  value: simple,
                  checked: simple == _simple,
                  height: 76,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr(simple ? 'Vue simple' : 'Vue avancée')),
                      Text(
                        context.tr(
                          simple
                              ? 'Budget et dernières dépenses'
                              : 'Projections, comparaisons et conseils',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (!hidden)
            IconButton(
              tooltip: context.tr('Paramètres'),
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              ),
            ),
          if (context.read<CloudSession?>() != null)
            IconButton(
              tooltip: context.tr('Mon profil'),
              icon: const Icon(Icons.account_circle_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(margin, kSpace8, margin, kSpace24),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildMonthSelector(context),
              const SizedBox(height: kSpace12),
              if (guide)
                _FirstSteps(
                  limit: budget.limit,
                  onBudget: widget.onBudget!,
                  onDismiss: () => _finishGuide(owner),
                )
              else if (wide) ...[
                _columns(overview, controls),
              ] else ...[
                overview,
                controls,
              ],
              if (!hidden && current) const UpcomingBills(),
              if (!hidden) BudgetAlertBanner(budgetInfo: budget),
              if (!_simple && !hidden && current) CategoryAlerts(month: _month),
              if (!guide) ...[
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
                          onPressed: () => widget.onSeeAll!(_selected),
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
                      child: ExpenseTile(
                        expense: expense,
                        pastel: true,
                        hideAmount: hidden,
                        onTap: hidden
                            ? null
                            : () => Navigator.pushNamed(
                                context,
                                Routes.form,
                                arguments: expense,
                              ),
                      ),
                    ),
                if (!hidden && tip != null && entries.isNotEmpty)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.lightbulb_outline),
                      title: Text(tip.text),
                      subtitle: Text(context.tr('Ouvrir le coach')),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const CoachScreen(),
                        ),
                      ),
                    ),
                  ),
                if (showInsights &&
                    (previous!.isNotEmpty ||
                        projection != null ||
                        widget.onStatistics != null))
                  insights,
              ],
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
