import 'dart:async';

import '../language.dart';
import '../widgets/financial_overview_card.dart';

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
  const ExpensesScreen({
    super.key,
    this.showAddButton = true,
    this.initialMonth,
    this.initialRange,
    this.initialCategory,
  });

  final bool showAddButton;
  final DateTime? initialMonth;
  final DateTimeRange? initialRange;
  final String? initialCategory;

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  // Garder le focus quand le clavier impose le défilement des filtres.
  final _searchKey = GlobalKey();
  final TextEditingController _searchController = TextEditingController();
  List<Expense>? _source;
  ExpenseFilters? _lastFilters;
  late List<Expense> _results;
  late ExpenseFilters _filters = ExpenseFilters()
    ..category = widget.initialCategory
    ..range =
        widget.initialRange ??
        (widget.initialMonth == null ? null : monthRange(widget.initialMonth!));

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
    final provider = context.read<ExpenseProvider>();
    final user = provider.userId;
    final photos = context.read<PhotoExpenseProvider?>();
    final action = await _sheet<ExpenseAction>(
      ExpenseDetailsSheet(
        expense: expense,
        badge: badge,
        photos: photos,
        session: photos?.scanSession,
      ),
    );
    if (!mounted || provider.userId != user || action == null) return;
    if (action == ExpenseAction.edit) {
      _openEditForm(context, expense);
    } else if (await _confirmDelete(context, expense) &&
        mounted &&
        provider.userId == user) {
      await _deleteWithUndo(provider, expense);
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
  Future<void> _deleteWithUndo(
    ExpenseProvider provider,
    Expense expense,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final user = provider.userId;
    final photos = context.read<PhotoExpenseProvider?>();
    final hold = Completer<void>();
    photos?.retainForUndo(expense.id, hold.future);
    bool active() => messenger.mounted && provider.userId == user;
    final restored = context.tr('Dépense restaurée');
    final failed = context.tr('Impossible de restaurer cette dépense.');
    Future<void> undo() async {
      if (!active()) return;
      var message = restored;
      try {
        await provider.commit(after: expense);
      } catch (_) {
        message = failed;
      }
      if (active()) messenger.showSnackBar(SnackBar(content: Text(message)));
    }

    try {
      try {
        await provider.commit(before: expense);
      } catch (_) {
        if (mounted && active()) {
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                context.tr('Impossible de supprimer cette dépense.'),
              ),
            ),
          );
        }
        return;
      }
      if (!mounted || !active()) return;
      AppMotion.feedback(context, confirm: true);
      Future<void>? restoring;
      final notice = messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          persist: false,
          content: Text(context.tr('Dépense supprimée')),
          action: SnackBarAction(
            label: context.tr('ANNULER'),
            onPressed: () {
              restoring ??= undo();
            },
          ),
        ),
        snackBarAnimationStyle: AppMotion.overlay(context),
      );
      await notice.closed;
      await restoring;
    } finally {
      hold.complete();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<BudgetVisibility?>()?.hidden == true) {
      return HiddenAmountsScreen(context.tr('Mes dépenses'));
    }
    final provider = context.watch<ExpenseProvider>();
    final capture = context.watch<CaptureProvider?>();
    final photos = context.watch<PhotoExpenseProvider?>();
    final expenses = provider.all;
    if (!identical(_source, expenses) || _lastFilters != _filters) {
      _results = _filters.results(expenses);
      _source = expenses;
      _lastFilters = _filters;
    }
    final filteredExpenses = _results;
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
    final user = provider.userId;
    final extraFilters =
        _filters.minimum != null ||
        _filters.maximum != null ||
        _filters.sort != SortOrder.dateDesc;
    final periodOnly =
        _filters.range != null &&
        _filters.query.trim().isEmpty &&
        _filters.category == null &&
        !extraFilters;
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
            range: _filters.range,
            onRange: (range) =>
                _apply(ExpenseFilters.copy(_filters)..range = range),
          ),
          const SizedBox(height: kSpace12),
          TextField(
            key: _searchKey,
            controller: _searchController,
            onChanged: (value) =>
                _apply(ExpenseFilters.copy(_filters)..query = value),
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
            if (extraFilters)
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
    final empty = expenses.isEmpty && (!_filters.active || periodOnly);
    final results = filteredExpenses.isEmpty
        ? SingleChildScrollView(
            padding: EdgeInsets.only(
              bottom: widget.showAddButton ? 88 : kSpace20,
            ),
            child: EmptyState(
              icon: empty ? Icons.receipt_long_outlined : Icons.search_off,
              message: empty
                  ? context.tr('Vos dépenses apparaîtront ici.')
                  : periodOnly
                  ? context.tr('Aucune dépense pour cette période.')
                  : context.tr('Aucune dépense ne correspond aux critères.'),
              actionLabel: empty
                  ? context.tr('Ajouter une dépense')
                  : periodOnly
                  ? context.tr('Toutes les dates')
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
                    background: Container(
                      alignment: AlignmentDirectional.centerStart,
                      padding: const EdgeInsetsDirectional.only(
                        start: kSpace24,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        borderRadius: AppRadii.card,
                      ),
                      child: Icon(
                        Icons.edit_outlined,
                        color: theme.colorScheme.onPrimary,
                      ),
                    ),
                    secondaryBackground: Container(
                      alignment: AlignmentDirectional.centerEnd,
                      padding: const EdgeInsetsDirectional.only(end: kSpace24),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.error,
                        borderRadius: AppRadii.card,
                      ),
                      child: Icon(
                        Icons.delete,
                        color: theme.colorScheme.onError,
                      ),
                    ),
                    confirmDismiss: (direction) async {
                      if (direction == DismissDirection.startToEnd) {
                        _openEditForm(context, expense);
                        return false;
                      }
                      if (await _confirmDelete(context, expense) &&
                          mounted &&
                          provider.userId == user) {
                        // The provider removes the row only after storage succeeds.
                        unawaited(_deleteWithUndo(provider, expense));
                      }
                      return false;
                    },
                    child: ExpenseTile(
                      expense: expense,
                      groupedByDay: grouped,
                      pastel: true,
                      badge: badge,
                      onTap: () => _details(expense, badge),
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
              isLabelVisible: extraFilters,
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
  const _ExpensesSummary({
    required this.total,
    required this.count,
    required this.range,
    required this.onRange,
  });
  final DateTimeRange? range;
  final ValueChanged<DateTimeRange?> onRange;
  final double total;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onPrimary;
    final dates = range;
    final now = DateTime.now();
    final anchor = dates?.start ?? now;
    final whole =
        anchor.day == 1 &&
        DateUtils.isSameDay(dates?.end, monthRange(anchor).end);
    final label = dates == null
        ? context.tr('Toutes les dates')
        : whole
        ? context.month(monthLabel(monthKey(anchor)))
        : '${formatDate(anchor)} – ${formatDate(dates.end)}';
    Widget step(int delta) {
      final current = dates == null && delta > 0;
      final target = current
          ? now
          : DateTime(anchor.year, anchor.month + delta);
      return IconButton(
        tooltip: context.tr(
          current
              ? 'Mois courant'
              : delta < 0
              ? 'Mois précédent'
              : 'Mois suivant',
        ),
        color: ink,
        onPressed: target.year < 2000 || target.year > now.year + 5
            ? null
            : () => onRange(monthRange(target)),
        icon: Icon(delta < 0 ? Icons.chevron_left : Icons.chevron_right),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.primary,
        borderRadius: AppRadii.card,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: kSpace20,
          vertical: kSpace8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                step(-1),
                Expanded(
                  child: PopupMenuButton<bool>(
                    tooltip: context.tr('Période'),
                    onSelected: (current) =>
                        onRange(current ? monthRange(now) : null),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: false,
                        child: Text(context.tr('Toutes les dates')),
                      ),
                      PopupMenuItem(
                        value: true,
                        child: Text(context.tr('Mois courant')),
                      ),
                    ],
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: ink,
                              ),
                            ),
                          ),
                          Icon(Icons.arrow_drop_down, color: ink),
                        ],
                      ),
                    ),
                  ),
                ),
                step(1),
              ],
            ),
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
                    fillMessage(
                      context.tr(
                        count > 1 ? '{0} transactions' : '{0} transaction',
                      ),
                      ['$count'],
                    ),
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
