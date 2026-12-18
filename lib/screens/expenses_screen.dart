import 'package:smart_expense_ai/photo_expense/photo_provider.dart';
import 'package:smart_expense_ai/photo_expense/photo_screen.dart';

import 'dart:async';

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
  Timer? _debounce;
  String _query = '';
  String? _category;
  DateTimeRange? _range;
  SortOrder _sort = SortOrder.dateDesc;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() => _query = value.trim());
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() => _query = '');
  }

  void _resetFilters() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() {
      _query = '';
      _category = null;
      _range = null;
    });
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
      builder: (dialogContext) => AlertDialog(
        title: const Text('Supprimer cette dépense ?'),
        content: Text(expense.description),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Non'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Oui'),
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
        content: const Text('Dépense supprimée'),
        action: SnackBarAction(
          label: 'ANNULER',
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
    final filteredExpenses = applyFilters(
      expenses,
      query: _query,
      category: _category,
      range: _range,
      sort: _sort,
    );
    final filteredTotal = StatsService.total(filteredExpenses);
    final hasActiveFilters =
        _query.isNotEmpty || _category != null || _range != null;

    return Scaffold(
      appBar: brandBar(
        context,
        'Mes dépenses',
        actions: [
          if (photos != null) const ScanButton(),
          PopupMenuButton<SortOrder>(
            tooltip: 'Trier : ${_sort.label}',
            initialValue: _sort,
            onSelected: (sort) => setState(() => _sort = sort),
            itemBuilder: (context) => [
              for (final sort in SortOrder.values)
                PopupMenuItem<SortOrder>(
                  value: sort,
                  child: Row(
                    children: [
                      Icon(
                        sort == _sort ? Icons.check : Icons.sort,
                        size: 18,
                        color: sort == _sort
                            ? Theme.of(context).colorScheme.primary
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Text(sort.label),
                    ],
                  ),
                ),
            ],
            icon: const Icon(Icons.sort),
          ),
        ],
      ),

      body: _ExpenseBody(
        header: [
          Padding(
            padding: pageInsets(context, bottom: 10),
            child: TextField(
              key: _searchKey,
              controller: _searchController,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Rechercher une dépense',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _searchController,
                  builder: (context, value, _) => value.text.isEmpty
                      ? const SizedBox.shrink()
                      : IconButton(
                          tooltip: 'Effacer la recherche',
                          icon: const Icon(Icons.clear),
                          onPressed: _clearSearch,
                        ),
                ),

                isDense: true,
              ),
            ),
          ),
          FilterBar(
            selectedCategory: _category,
            dateRange: _range,
            resultCount: filteredExpenses.length,
            total: filteredTotal,
            onCategoryChanged: (category) =>
                setState(() => _category = category),
            onDateRangeChanged: (range) => setState(() => _range = range),
            onReset: _resetFilters,
          ),
        ],
        results: filteredExpenses.isEmpty
            ? SingleChildScrollView(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.receipt_long, size: 70),
                    const SizedBox(height: 16),
                    Text(
                      _query.isNotEmpty
                          ? 'Aucune dépense ne correspond à « $_query »'
                          : hasActiveFilters
                          ? 'Aucune dépense ne correspond aux filtres'
                          : 'Aucune dépense pour le moment',
                      style: const TextStyle(fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    const Text('Vos dépenses apparaîtront ici.'),
                  ],
                ),
              )
            : ListView.builder(
                padding: pageInsets(
                  context,
                  bottom: widget.showAddButton ? 88 : 20,
                ),
                itemCount: filteredExpenses.length,
                itemBuilder: (context, index) {
                  final expense = filteredExpenses[index];
                  final payment = capture?.forExpense(expense.id);

                  return Dismissible(
                    key: ValueKey(expense.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 24),
                      color: Theme.of(context).colorScheme.error,
                      child: const Icon(Icons.delete, color: Colors.white),
                    ),
                    confirmDismiss: (_) => _confirmDelete(context, expense),
                    onDismissed: (_) =>
                        _deleteWithUndo(context, provider, expense),
                    child: GestureDetector(
                      onTap: () => _openEditForm(context, expense),
                      child: ExpenseTile(
                        expense: expense,
                        badge: photos?.meta(expense.id) != null
                            ? ScanBadge(photos!.meta(expense.id)!)
                            : payment == null
                            ? null
                            : Chip(
                                visualDensity: VisualDensity.compact,
                                label: const Text('Wallet'),
                                avatar: payment.reviewed
                                    ? null
                                    : const Icon(
                                        Icons.circle,
                                        size: 10,
                                        semanticLabel: 'À vérifier',
                                      ),
                              ),
                      ),
                    ),
                  );
                },
              ),
      ),

      // Bouton pour ajouter une nouvelle dépense.
      floatingActionButton: widget.showAddButton
          ? FloatingActionButton(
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
  final List<Widget> header;
  final Widget results;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight <
            MediaQuery.textScalerOf(context).scale(320)) {
          return NestedScrollView(
            headerSliverBuilder: (_, _) => [
              SliverToBoxAdapter(child: Column(children: header)),
            ],
            body: results,
          );
        }
        return Column(
          children: [
            ...header,
            Expanded(child: Center(child: results)),
          ],
        );
      },
    );
  }
}
