import 'package:smart_expense_ai/photo_expense/photo_provider.dart';
import 'package:smart_expense_ai/photo_expense/photo_screen.dart';

import '../widgets/brand.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'dart:async';

import '../models/expense.dart';
import '../models/app_category.dart';
import '../models/category_rule.dart';
import '../models/classification_result.dart';
import '../providers/expense_provider.dart';
import '../providers/rules_provider.dart';
import '../services/classifier_service.dart';
import '../theme/app_theme.dart';
import '../theme/category_style.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import '../widgets/ai_suggestion_banner.dart';
import '../widgets/remember_rule_option.dart';

class ExpensesFormScreen extends StatefulWidget {
  final Expense? expense;

  final bool returnDraft;
  final ScanResult? scan;
  const ExpensesFormScreen({
    super.key,
    this.expense,
    this.returnDraft = false,
    this.scan,
  });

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

  // Suggestion IA et délai de 300 ms sur la description.
  Timer? _descriptionDebounce;
  ClassificationResult? _result;

  // Passe à true dès que l'utilisateur choisit la catégorie lui-même.
  bool _categoryManual = false;

  // Règle à mémoriser si la case est cochée à l'enregistrement.
  bool _rememberRule = false;
  String _ruleKeyword = '';

  RulesProvider? _rulesProvider(BuildContext context) {
    try {
      return context.read<RulesProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();

    final expense = widget.expense;
    _categoryManual = _isEditing;

    // Préremplit les champs lorsque le formulaire reçoit une dépense existante.
    if (expense != null) {
      _descriptionController.text = expense.description;
      _amountController.text = widget.scan == null
          ? expense.amountMad.toString()
          : expense.amountMad == 0
          ? ''
          : expense.amountMad.toStringAsFixed(2).replaceAll('.', ',');
      _selectedDate = expense.date;

      _selectedCategory = AppCategory.names.contains(expense.category)
          ? expense.category
          : AppCategory.names.first;

      _result = classify(
        expense.description,
        _rulesProvider(context)?.rules ?? const <CategoryRule>[],
      );
    }
  }

  @override
  void dispose() {
    // Annule le délai en attente pour éviter un setState après la fermeture.
    _descriptionDebounce?.cancel();
    // Libère les contrôleurs lorsque l'écran du formulaire est fermé.
    _descriptionController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _onDescriptionChanged(String value) {
    _descriptionDebounce?.cancel();
    final text = value.trim();

    if (text.isEmpty) {
      setState(() {
        _result = null;
        _rememberRule = false;
        _ruleKeyword = '';
        _categoryManual = _isEditing;
      });
      return;
    }

    _descriptionDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      final result = classify(
        text,
        _rulesProvider(context)?.rules ?? const <CategoryRule>[],
      );
      setState(() {
        _result = result;
        _rememberRule = false;
        _ruleKeyword = '';
        // La suggestion ne remplace la catégorie que si elle n'est pas manuelle.
        if (!_categoryManual && AppCategory.names.contains(result.category)) {
          _selectedCategory = result.category;
        }
      });
    });
  }

  void _acceptSuggestion() {
    final result = _result;
    if (result == null) return;
    setState(() {
      if (AppCategory.names.contains(result.category)) {
        _selectedCategory = result.category;
      }
      _categoryManual = true;
      _rememberRule = false;
      _ruleKeyword = '';
    });
  }

  void _markCategoryManual() {
    if (!_categoryManual) {
      setState(() => _categoryManual = true);
    }
  }

  bool get _showRememberRule {
    final result = _result;
    return _categoryManual &&
        result != null &&
        _selectedCategory != result.category;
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

    // Mémorise la correction manuelle si l'option est cochée.
    if (_showRememberRule && _rememberRule && _ruleKeyword.trim().isNotEmpty) {
      _rulesProvider(context)?.addUserRule(
        CategoryRule(
          keyword: _ruleKeyword.trim(),
          category: _selectedCategory,
          isUser: true,
        ),
      );
    }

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

    if (widget.returnDraft) {
      Navigator.pop(context, expense);
      return;
    }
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
    final photos = context.watch<PhotoExpenseProvider?>();
    final scan = widget.scan;
    final id = widget.expense?.id;
    return Scaffold(
      appBar: brandBar(
        context,
        scan != null
            ? 'Vérifier la dépense'
            : _isEditing
            ? 'Modifier une dépense'
            : 'Ajouter une dépense',
        actions: photos != null && !widget.returnDraft
            ? [const ScanButton()]
            : null,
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
                    if (scan != null) ScanDetails(scan),
                    if (id != null &&
                        photos?.meta(id)?.status == ScanStatus.autoSaved)
                      TextButton.icon(
                        onPressed: () => photos!.confirm(id),
                        icon: const Icon(Icons.verified_outlined),
                        label: const Text('Marquer comme vérifié'),
                      ),
                    TextFormField(
                      controller: _descriptionController,
                      onChanged: _onDescriptionChanged,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        hintText: 'Exemple : Courses alimentaires',
                        prefixIcon: Icon(Icons.edit_note_rounded),
                      ),
                      validator: Validators.validateDescription,
                    ),
                    if (_result != null) ...[
                      const SizedBox(height: kSpace8),
                      AiSuggestionBanner(
                        result: _result!,
                        onAccept: _acceptSuggestion,
                        onChange: _markCategoryManual,
                      ),
                    ],
                    const SizedBox(height: kSpace16),
                    TextFormField(
                      controller: _amountController,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                      ),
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
                    const Divider(height: 16),
                    const SizedBox(height: 12),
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
                    if (scan != null)
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final category in AppCategory.names)
                            ChoiceChip(
                              label: Text(category),
                              selected: _selectedCategory == category,
                              onSelected: (_) => setState(() {
                                _selectedCategory = category;
                                _categoryManual = true;
                                _rememberRule = false;
                              }),
                            ),
                        ],
                      )
                    else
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
                            // Un choix manuel reste prioritaire sur la suggestion.
                            setState(() {
                              _selectedCategory = value;
                              _categoryManual = true;
                              _rememberRule = false;
                              _ruleKeyword = '';
                            });
                          }
                        },
                      ),
                    if (_showRememberRule) ...[
                      const SizedBox(height: kSpace8),
                      RememberRuleOption(
                        key: ValueKey(
                          suggestedRuleKeyword(_descriptionController.text),
                        ),
                        suggestedKeyword: suggestedRuleKeyword(
                          _descriptionController.text,
                        ),
                        onChanged: (keyword) {
                          setState(() {
                            _ruleKeyword = keyword?.trim() ?? '';
                            _rememberRule = _ruleKeyword.isNotEmpty;
                          });
                        },
                      ),
                    ],
                    const SizedBox(height: kSpace24),
                    if (scan != null)
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Annuler'),
                      ),
                    ElevatedButton.icon(
                      onPressed: _saving ? null : _saveExpense,
                      icon: Icon(_isEditing ? Icons.save : Icons.add),
                      label: Text(
                        _isEditing
                            ? scan != null
                                  ? 'Enregistrer'
                                  : 'Enregistrer les modifications'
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
