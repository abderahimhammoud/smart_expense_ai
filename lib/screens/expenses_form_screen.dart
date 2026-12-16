import '../widgets/brand.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/expense.dart';
import '../models/app_category.dart';
import '../providers/expense_provider.dart';
import '../theme/app_theme.dart';
import '../theme/category_style.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';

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

  // Empêche un second enregistrement pendant que le premier s'exécute.
  bool _saving = false;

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

  Future<void> _selectDate(FormFieldState<DateTime> field) async {
    // Ouvre le calendrier et conserve la date choisie par l'utilisateur.
    final today = DateTime.now();
    final lastDate = DateTime(today.year, today.month, today.day);
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isAfter(lastDate) ? lastDate : _selectedDate,
      firstDate: DateTime(2020),
      lastDate: lastDate,
    );

    if (pickedDate != null) {
      setState(() {
        _selectedDate = pickedDate;
      });
      field.didChange(pickedDate);
    }
  }

  void _saveExpense() {
    // Ignore les clics suivants tant que l'enregistrement est en cours.
    if (_saving) return;

    // N'enregistre rien tant que les champs du formulaire ne sont pas valides.
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    // Accepte aussi la virgule comme séparateur décimal.
    final amount = double.parse(
      _amountController.text.trim().replaceAll(',', '.'),
    );

    // read récupère le provider sans écouter ses changements dans ce formulaire.
    final provider = context.read<ExpenseProvider>();
    final messenger = ScaffoldMessenger.of(context);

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
    messenger.showSnackBar(
      const SnackBar(content: Text('Dépense enregistrée')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: brandBar(
        context,
        _isEditing ? 'Modifier une dépense' : 'Ajouter une dépense',
      ),
      body: SingleChildScrollView(
        padding: pageInsets(context, bottom: 40),
        child: Reveal(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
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
                        prefixIcon: Icon(Icons.edit_note_rounded),
                      ),
                      validator: Validators.validateDescription,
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
                        prefixIcon: Icon(Icons.payments_outlined),
                      ),
                      validator: Validators.validateAmount,
                    ),
                    const SizedBox(height: kSpace16),
                    // Inclut la date dans la validation du formulaire avant l'enregistrement.
                    FormField<DateTime>(
                      initialValue: _selectedDate,
                      validator: Validators.validateDate,
                      builder: (field) => InkWell(
                        onTap: () => _selectDate(field),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Date',
                            prefixIcon: const Icon(Icons.calendar_today),
                            errorText: field.errorText,
                          ),
                          child: Text(formatDate(_selectedDate)),
                        ),
                      ),
                    ),
                    const SizedBox(height: kSpace16),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _selectedCategory,
                      decoration: const InputDecoration(
                        labelText: 'Catégorie',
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
                              Flexible(
                                child: Text(
                                  category,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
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
                      onPressed: _saving ? null : _saveExpense,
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
          ),
        ),
      ),
    );
  }
}
