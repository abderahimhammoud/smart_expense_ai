import '../widgets/brand.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/expense.dart';
import '../providers/expense_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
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
    // watch reconstruit l'écran lorsque la liste des dépenses change.
    final expenses = context.watch<ExpenseProvider>().all;

    // Trie une copie pour afficher les dépenses les plus récentes en premier.
    final sortedExpenses = List<Expense>.from(expenses)
      ..sort((a, b) => b.date.compareTo(a.date));

    return Scaffold(
      appBar: brandBar(context, 'Mes dépenses'),
      // Affiche un message vide ou la liste des dépenses triées.
      body: sortedExpenses.isEmpty
          ? Center(
              child: SingleChildScrollView(
                padding: pageInsets(context),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.receipt_long,
                      size: 70,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    SizedBox(height: kSpace16),
                    Text(
                      'Aucune dépense pour le moment',
                      style: TextStyle(
                        fontSize: 16,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    SizedBox(height: kSpace8),
                    Text(
                      'Vos dépenses apparaîtront ici.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: pageInsets(context, bottom: showAddButton ? 96 : 24),
              itemCount: sortedExpenses.length,
              itemBuilder: (context, index) {
                final expense = sortedExpenses[index];

                // Réutilise la tuile commune ; toucher une tuile lance la modification.
                final month = monthKey(expense.date);
                final first =
                    index == 0 ||
                    monthKey(sortedExpenses[index - 1].date) != month;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (first)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
                        child: Text(
                          monthLabel(month),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ExpenseTile(
                      expense: expense,
                      onTap: () => _openEditForm(context, expense),
                    ),
                  ],
                );
              },
            ),
      floatingActionButton: !showAddButton
          ? null
          : FloatingActionButton(
              // Le bouton ouvre le formulaire en mode ajout.
              onPressed: () => _openAddForm(context),
              tooltip: 'Ajouter une dépense',
              child: const Icon(Icons.add),
            ),
    );
  }
}
