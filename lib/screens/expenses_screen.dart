import '../language.dart';

import 'package:smart_expense_ai/photo_expense/photo_provider.dart';
import 'package:smart_expense_ai/photo_expense/photo_screen.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/expense_filter_sheet.dart';
import '../widgets/expense_details_sheet.dart';
import '../widgets/empty_state.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/expense.dart';
import '../wallet_capture/capture_provider.dart';
import '../providers/expense_provider.dart';
import '../services/stats_service.dart';
import '../utils/expense_filters.dart';
import '../widgets/expense_tile.dart';
import '../widgets/filter_bar.dart';
import '../widgets/brand.dart';
import 'expenses_form_screen.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key, this.showAddButton = true});

  final bool showAddButton;

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  // Garder le focus quand le clavier impose le défilement des filtres.
  final _searchKey = GlobalKey();
  final TextEditingController _searchController = TextEditingController();
  ExpenseFilters _filters = ExpenseFilters();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _apply(ExpenseFilters filters) {
    if (_searchController.text != filters.query) {
      _searchController.text = filters.query;
    }
    setState(() => _filters = filters);
  }

  Future<T?> _sheet<T>(Widget content) {
    FocusScope.of(context).unfocus();
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: AppMotion.overlay(context),
      builder: (_) => SafeArea(top: false, child: content),
    );
  }

  Future<void> _openFilters() async {
    final value = await _sheet<ExpenseFilters>(
      ChangeNotifierProvider.value(
        value: context.read<ExpenseProvider>(),
        child: ExpenseFilterSheet(initial: _filters),
      ),
    );
    if (mounted && value != null) _apply(value);
  }

  Future<void> _details(Expense expense, Widget? badge) async {
    final action = await _sheet<ExpenseAction>(
      ExpenseDetailsSheet(expense: expense, badge: badge),
    );
    if (!mounted || action == null) return;
    if (action == ExpenseAction.edit) {
      _openEditForm(context, expense);
    } else if (await _confirmDelete(context, expense) && mounted) {
      _deleteWithUndo(context, context.read<ExpenseProvider>(), expense);
    }
  }

  // Ouvrir le formulaire pour ajouter une dépense.
  void _openAddForm(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ExpensesFormScreen()),
    );
  }

  // Ouvrir le formulaire pour modifier une dépense.
  void _openEditForm(BuildContext context, Expense expense) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ExpensesFormScreen(expense: expense)),
    );
  }

  // Demander confirmation avant de supprimer une dépense.
  Future<bool> _confirmDelete(BuildContext context, Expense expense) async {
    final confirmed = await showDialog<bool>(
      context: context,
      animationStyle: AppMotion.overlay(context),
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text(context.tr('Supprimer cette dépense ?')),
        content: Text(expense.description),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.tr('Non')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.tr('Oui')),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  // Supprimer la dépense et proposer de l'annuler.
  void _deleteWithUndo(
    BuildContext context,
    ExpenseProvider provider,
    Expense expense,
  ) {
    final messenger = ScaffoldMessenger.of(context);
    provider.delete(expense.id);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(context.tr('Dépense supprimée')),
        action: SnackBarAction(
          label: context.tr('ANNULER'),
          onPressed: () => provider.add(expense),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ExpenseProvider>();
    final capture = context.watch<CaptureProvider?>();
    final photos = context.watch<PhotoExpenseProvider?>();
    final expenses = provider.all;
    final filteredExpenses = _filters.results(expenses);
    final grouped =
        _filters.sort == SortOrder.dateDesc ||
        _filters.sort == SortOrder.dateAsc;
    final days = <DateTime, double>{};
    DateTime day(Expense expense) => DateUtils.dateOnly(expense.date.toLocal());
    if (grouped) {
      for (final expense in filteredExpenses) {
        days.update(
          day(expense),
          (sum) => sum + expense.amountMad,
          ifAbsent: () => expense.amountMad,
        );
      }
    }
    final theme = Theme.of(context);
    final side = pageInsets(context).left;
    final header = Padding(
      padding: EdgeInsets.fromLTRB(side, kSpace8, side, kSpace4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ExpensesSummary(
            total: StatsService.total(filteredExpenses),
            count: filteredExpenses.length,
          ),
          const SizedBox(height: kSpace12),
          TextField(
            key: _searchKey,
            controller: _searchController,
            onChanged: (value) => setState(() => _filters.query = value),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: context.tr('Rechercher une dépense'),
              hintMaxLines: 3,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _filters.query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: context.tr('Effacer la recherche'),
                      icon: const Reveal(
                        duration: AppMotion.fast,
                        distance: 2,
                        child: Icon(Icons.close),
                      ),
                      onPressed: () =>
                          _apply(ExpenseFilters.copy(_filters)..query = ''),
                    ),
              isDense: true,
            ),
          ),
          if (expenses.isNotEmpty || _filters.active) ...[
            const SizedBox(height: kSpace8),
            FilterBar(selection: _filters, onChanged: _apply),
            if (_filters.active)
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (_filters.minimum != null || _filters.maximum != null)
                    Text(
                      [
                        if (_filters.minimum != null)
                          'Min. ${formatMad(_filters.minimum!)}',
                        if (_filters.maximum != null)
                          'Max. ${formatMad(_filters.maximum!)}',
                      ].join(' · '),
                    ),
                  if (_filters.sort != SortOrder.dateDesc)
                    Reveal(
                      key: ValueKey(_filters.sort),
                      child: Text(context.tr(_filters.sort.label)),
                    ),
                  if (filteredExpenses.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => _apply(ExpenseFilters()),
                      icon: const Icon(Icons.refresh),
                      label: Text(context.tr('Réinitialiser')),
                    ),
                ],
              ),
          ],
        ],
      ),
    );
    final empty = expenses.isEmpty && !_filters.active;
    final results = filteredExpenses.isEmpty
        ? SingleChildScrollView(
            padding: EdgeInsets.only(
              bottom: widget.showAddButton ? 88 : kSpace20,
            ),
            child: EmptyState(
              icon: empty ? Icons.receipt_long_outlined : Icons.search_off,
              message: empty
                  ? context.tr('Vos dépenses apparaîtront ici.')
                  : context.tr('Aucune dépense ne correspond aux critères.'),
              actionLabel: empty
                  ? context.tr('Ajouter une dépense')
                  : context.tr('Réinitialiser les filtres'),
              onAction: empty
                  ? () => _openAddForm(context)
                  : () => _apply(ExpenseFilters()),
            ),
          )
        : ListView.builder(
            padding: pageInsets(
              context,
              bottom: widget.showAddButton ? 88 : kSpace20,
            ),
            itemCount: filteredExpenses.length,
            itemBuilder: (context, index) {
              final expense = filteredExpenses[index];
              final payment = capture?.forExpense(expense.id);
              final scan = photos?.meta(expense.id);
              final badge = scan != null
                  ? ScanBadge(scan)
                  : payment == null
                  ? null
                  : Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(context.tr('Wallet')),
                      avatar: payment.reviewed
                          ? null
                          : Tooltip(
                              message: context.tr('À vérifier'),
                              child: Icon(Icons.circle, size: 10),
                            ),
                    );
              final date = day(expense);
              final first =
                  grouped &&
                  (index == 0 || day(filteredExpenses[index - 1]) != date);
              return Column(
                key: ValueKey(expense.id),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (first) _DateHeader(date: date, total: days[date]!),
                  Dismissible(
                    key: ValueKey(expense.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: kSpace24),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.error,
                        borderRadius: AppRadii.card,
                      ),
                      child: Icon(
                        Icons.delete,
                        color: theme.colorScheme.onError,
                      ),
                    ),
                    confirmDismiss: (_) => _confirmDelete(context, expense),
                    onDismissed: (_) =>
                        _deleteWithUndo(context, provider, expense),
                    child: ExpenseTile(
                      expense: expense,
                      pastel: true,
                      badge: badge,
                      onTap: () => _openEditForm(context, expense),
                      onDetails: () => _details(expense, badge),
                    ),
                  ),
                ],
              );
            },
          );
    return Scaffold(
      appBar: brandBar(
        context,
        context.tr('Mes dépenses'),
        actions: [
          if (photos != null) const ScanButton(),
          IconButton(
            tooltip: context.tr('Filtres et tri'),
            onPressed: _openFilters,
            icon: Badge(
              isLabelVisible: _filters.active,
              child: const Icon(Icons.tune_rounded),
            ),
          ),
        ],
      ),
      body: _ExpenseBody(header: header, results: results),
      // Bouton pour ajouter une nouvelle dépense.
      floatingActionButton: widget.showAddButton
          ? FloatingActionButton(
              tooltip: context.tr('Ajouter une dépense'),
              onPressed: () => _openAddForm(context),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}

/// En paysage ou avec un clavier, les filtres peuvent occuper tout le corps.
/// Les laisser défiler avec les résultats quand la hauteur est limitée.
class _ExpenseBody extends StatelessWidget {
  const _ExpenseBody({required this.header, required this.results});
  final Widget header;
  final Widget results;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight <
            MediaQuery.textScalerOf(context).scale(520)) {
          return NestedScrollView(
            headerSliverBuilder: (_, _) => [SliverToBoxAdapter(child: header)],
            body: results,
          );
        }
        return Column(
          children: [
            header,
            Expanded(child: Center(child: results)),
          ],
        );
      },
    );
  }
}

class _ExpensesSummary extends StatelessWidget {
  const _ExpensesSummary({required this.total, required this.count});
  final double total;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onPrimary;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.primary,
        borderRadius: AppRadii.card,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: kSpace20,
          vertical: kSpace16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: kSpace12,
                runSpacing: kSpace4,
                children: [
                  Text(
                    context.tr('Total des dépenses'),
                    style: theme.textTheme.labelLarge?.copyWith(color: ink),
                  ),
                  Text(
                    '$count transaction${count > 1 ? 's' : ''}',
                    style: theme.textTheme.bodySmall?.copyWith(color: ink),
                  ),
                ],
              ),
            ),
            const SizedBox(height: kSpace4),
            Reveal(
              key: ValueKey(total),
              duration: AppMotion.fast,
              distance: 3,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatMad(total),
                  style: theme.textTheme.displaySmall?.copyWith(color: ink),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateHeader extends StatelessWidget {
  const _DateHeader({required this.date, required this.total});
  final DateTime date;
  final double total;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final label = DateUtils.isSameDay(date, now)
        ? context.tr('Aujourd’hui').replaceAll('’', "'")
        : DateUtils.isSameDay(date, yesterday)
        ? context.tr('Hier')
        : formatDate(date);
    final text = Theme.of(context).textTheme;
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: kSpace4,
          vertical: kSpace8,
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: kSpace8,
          children: [
            Text(label, style: text.titleSmall),
            Text(formatMad(total), style: text.bodySmall),
          ],
        ),
      ),
    );
  }
}
