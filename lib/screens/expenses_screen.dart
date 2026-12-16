import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/expense.dart';
import '../providers/expense_provider.dart';
import '../widgets/expense_tile.dart';
import 'expenses_form_screen.dart';

class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key, this.showAddButton = true});
  final bool showAddButton;

  void _openAddForm(BuildContext context) {
    // Ouvre le formulaire sans dépense pour créer une nouvelle entrée.
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ExpensesFormScreen()),
    );
  }

  void _openEditForm(BuildContext context, Expense expense) {
    // Transmet la dépense sélectionnée pour préremplir le formulaire.
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ExpensesFormScreen(expense: expense)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final expenses = context.watch<ExpenseProvider>().all;

    // Trier les dépenses de la plus récente à la plus ancienne.
    final sortedExpenses = List<Expense>.from(expenses)
      ..sort((a, b) => b.date.compareTo(a.date));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes dépenses'),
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
              padding: EdgeInsets.only(bottom: showAddButton ? 88 : 0),
              itemCount: sortedExpenses.length,
              itemBuilder: (context, index) {
                final expense = sortedExpenses[index];

                return ExpenseTile(
                  expense: expense,
                  onTap: () => _openEditForm(context, expense),
                );
              },
            ),
      floatingActionButton: showAddButton
          ? FloatingActionButton(
              tooltip: 'Ajouter une dépense',
              onPressed: () => _openAddForm(context),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}
