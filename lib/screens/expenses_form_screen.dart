import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/expense.dart';
import '../models/app_category.dart';
import '../providers/expense_provider.dart';
import '../theme/app_theme.dart';
import '../theme/category_style.dart';
import '../utils/formatters.dart';

class ExpensesFormScreen extends StatefulWidget {
  final Expense? expense;

  const ExpensesFormScreen({super.key, this.expense});

  @override
  State<ExpensesFormScreen> createState() => _ExpensesFormScreenState();
}

class _ExpensesFormScreenState extends State<ExpensesFormScreen> {
  final _formKey = GlobalKey<FormState>();

  // Contrôlent le texte saisi dans les champs du formulaire.
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();

  // Valeurs choisies dans le formulaire avant l'enregistrement.
  DateTime _selectedDate = DateTime.now();
  String _selectedCategory = AppCategory.names.first;

  // La présence d'une dépense indique que le formulaire est en modification.
  bool get _isEditing => widget.expense != null;

  @override
  void initState() {
    super.initState();

    final expense = widget.expense;

    // Préremplit les champs lorsque le formulaire reçoit une dépense existante.
    if (expense != null) {
      _descriptionController.text = expense.description;
      _amountController.text = expense.amountMad.toString();
      _selectedDate = expense.date;

      _selectedCategory = AppCategory.names.contains(expense.category)
          ? expense.category
          : AppCategory.names.first;
    }
  }

  @override
  void dispose() {
    // Libère les contrôleurs lorsque l'écran du formulaire est fermé.
    _descriptionController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    // Ouvre le calendrier et conserve la date choisie par l'utilisateur.
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (pickedDate != null) {
      setState(() {
        _selectedDate = pickedDate;
      });
    }
  }

  void _saveExpense() {
    // N'enregistre rien tant que les champs du formulaire ne sont pas valides.
    if (!_formKey.currentState!.validate()) return;

    // Accepte aussi la virgule comme séparateur décimal.
    final amount = double.parse(
      _amountController.text.trim().replaceAll(',', '.'),
    );

    // read récupère le provider sans écouter ses changements dans ce formulaire.
    final provider = context.read<ExpenseProvider>();

    final expense = Expense(
      // Garde l'identifiant en modification, sinon en crée un nouveau.
      id:
          widget.expense?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      description: _descriptionController.text.trim(),
      amountMad: amount,
      date: _selectedDate,
      category: _selectedCategory,
    );

    // Met à jour la dépense existante ou ajoute une nouvelle dépense.
    if (_isEditing) {
      provider.update(expense);
    } else {
      provider.add(expense);
    }

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing ? 'Modifier une dépense' : 'Ajouter une dépense',
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(kSpace16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'Exemple : Courses alimentaires',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.description),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Veuillez saisir une description';
                  }
                  return null;
                },
              ),
              const SizedBox(height: kSpace16),
              TextFormField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Montant (MAD)',
                  hintText: 'Exemple : 25.50',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.money),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Veuillez saisir un montant';
                  }

                  final amount = double.tryParse(
                    value.trim().replaceAll(',', '.'),
                  );

                  if (amount == null) {
                    return 'Veuillez saisir un montant valide';
                  }

                  if (amount <= 0) {
                    return 'Le montant doit être positif';
                  }

                  return null;
                },
              ),
              const SizedBox(height: kSpace16),
              InkWell(
                onTap: _selectDate,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Date',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.calendar_today),
                  ),
                  child: Text(formatDate(_selectedDate)),
                ),
              ),
              const SizedBox(height: kSpace16),
              DropdownButtonFormField<String>(
                initialValue: _selectedCategory,
                decoration: const InputDecoration(
                  labelText: 'Catégorie',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.category),
                ),
                // Chaque catégorie reprend son icône et sa couleur du thème.
                items: AppCategory.names.map((category) {
                  final color = categoryColor(category);

                  return DropdownMenuItem<String>(
                    value: category,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(categoryIcon(category), color: color),
                        const SizedBox(width: kSpace8),
                        Text(category),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    // Met à jour la valeur sélectionnée et rafraîchit le menu.
                    setState(() {
                      _selectedCategory = value;
                    });
                  }
                },
              ),
              const SizedBox(height: kSpace24),
              ElevatedButton.icon(
                onPressed: _saveExpense,
                icon: Icon(_isEditing ? Icons.save : Icons.add),
                label: Text(
                  _isEditing
                      ? 'Enregistrer les modifications'
                      : 'Ajouter la dépense',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
