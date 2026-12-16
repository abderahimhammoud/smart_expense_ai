import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'expenses_form_screen.dart';
import '../models/expense.dart';
import '../providers/expense_provider.dart';
import '../utils/expense_filters.dart';
import '../widgets/expense_tile.dart';
import 'expenses_form_screen.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({
    super.key,
    this.showAddButton = true,
  });

  final bool showAddButton;

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  SortOrder _sort = SortOrder.dateDesc;

  // Ouvrir le formulaire pour ajouter une dépense.
  void _openAddForm(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ExpensesFormScreen(),
      ),
    );
  }

  // Ouvrir le formulaire pour modifier une dépense.
  void _openEditForm(BuildContext context, Expense expense) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ExpensesFormScreen(expense: expense),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final expenses = context.watch<ExpenseProvider>().all;
    final sortedExpenses = applyFilters(expenses, sort: _sort);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes dépenses'),
        actions: [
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

      body: sortedExpenses.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.receipt_long,
                    size: 70,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Aucune dépense pour le moment',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Vos dépenses apparaîtront ici.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: EdgeInsets.only(bottom: widget.showAddButton ? 88 : 0),
              itemCount: sortedExpenses.length,
              itemBuilder: (context, index) {
                final expense = sortedExpenses[index];

                return GestureDetector(
                  onTap: () => _openEditForm(context, expense),
                  child: ExpenseTile(
                    expense: expense,
                  ),
                );
              },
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
