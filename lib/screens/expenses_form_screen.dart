import '../providers/recurring_provider.dart';
import '../language.dart';

import '../data/default_rules.dart';
import '../services/voice_expense.dart';
import '../widgets/voice_dialog.dart';

import 'package:smart_expense_ai/photo_expense/photo_provider.dart';
import 'package:smart_expense_ai/photo_expense/photo_screen.dart';

import '../widgets/brand.dart';
import '../widgets/expense_date_picker.dart';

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
import '../widgets/category_picker_grid.dart';
import '../widgets/expense_amount_input.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import '../widgets/ai_suggestion_banner.dart';
import '../widgets/remember_rule_option.dart';

class ExpensesFormScreen extends StatefulWidget {
  final Expense? expense;
  final DateTime? initialDate;

  final bool startVoice;
  final bool returnDraft;
  final ScanResult? scan;
  const ExpensesFormScreen({
    super.key,
    this.expense,
    this.initialDate,
    this.startVoice = false,
    this.returnDraft = false,
    this.scan,
  });

  @override
  State<ExpensesFormScreen> createState() => _ExpensesFormScreenState();
}

class _ExpensesFormScreenState extends State<ExpensesFormScreen> {
  final _gridKey = GlobalKey();
  final _formKey = GlobalKey<FormState>();

  // Contrôlent le texte saisi dans les champs du formulaire.
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();

  // Valeurs choisies dans le formulaire avant l'enregistrement.
  DateTime _selectedDate = DateTime.now();
  late final List<String> _categories;
  late final String _defaultCategory;
  late String _selectedCategory;

  // La présence d'une dépense indique que le formulaire est en modification.
  bool get _isEditing => widget.expense != null;

  // Empêche un second enregistrement pendant que le premier s'exécute.
  Object? _scanSession;
  bool _saving = false;
  bool _submitted = false;
  bool _checkingExit = false;
  late final (String, String, String, DateTime) _initial;
  (String, String, String, DateTime) get _values => (
    _amountController.text.trim(),
    _descriptionController.text.trim(),
    _selectedCategory,
    _selectedDate,
  );
  bool get _changed => _values != _initial || _rememberRule;

  Future<void> _confirmExit() async {
    if (_saving || _checkingExit || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (!_changed) {
      Navigator.pop(context);
      return;
    }
    _checkingExit = true;
    FocusScope.of(context).unfocus();
    try {
      final discard = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(context.tr('Abandonner les modifications ?')),
          content: Text(
            context.tr('Les modifications de cette dépense seront perdues.'),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(dialog).colorScheme.error,
              ),
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(context.tr('Abandonner')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(context.tr('Continuer la saisie')),
            ),
          ],
        ),
      );
      if (discard == true &&
          mounted &&
          !_saving &&
          ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context);
      }
    } finally {
      _checkingExit = false;
    }
  }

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
    _selectedDate = widget.initialDate ?? DateTime.now();

    final expense = widget.expense;
    final history = context.read<ExpenseProvider?>()?.all ?? const <Expense>[];
    _categories = AppCategory.byUsage(history);
    _defaultCategory = history.any((e) => e.category == _categories.first)
        ? _categories.first
        : 'Autres';
    _selectedCategory = _defaultCategory;
    if (widget.scan != null || expense?.id.startsWith('scan-') == true) {
      _scanSession = context.read<PhotoExpenseProvider?>()?.scanSession;
    }
    _categoryManual = _isEditing;
    if (widget.startVoice && !_isEditing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) _dictate();
      });
    }

    // Préremplit les champs lorsque le formulaire reçoit une dépense existante.
    if (expense != null) {
      _descriptionController.text = expense.description == expense.category
          ? ''
          : expense.description;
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
        widget.scan?.extraction.classificationText ?? expense.description,
        (widget.scan == null
                ? null
                : context.read<PhotoExpenseProvider?>()?.rules.rules) ??
            _rulesProvider(context)?.rules ??
            const <CategoryRule>[],
      );
    }
    _initial = _values;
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

  String? _voiceFeedback;
  Future<void> _dictate() async {
    final expenses = context.read<ExpenseProvider?>();
    final owner = expenses?.userId;
    final speech = await listenForSpeech(context, noteOnly: _isEditing);
    if (!mounted ||
        speech == null ||
        owner != expenses?.userId ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (_isEditing) {
      _descriptionController.text = '${_descriptionController.text} $speech'
          .trim();
      _onDescriptionChanged(_descriptionController.text);
      return;
    }
    final draft = VoiceExpense.parse(
      speech,
      now: DateTime.now(),
      rules: _rulesProvider(context)?.rules ?? defaultRules,
    );
    if (_amountController.text.isNotEmpty ||
        _descriptionController.text.isNotEmpty) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(context.tr('Remplacer la saisie par cette dictée ?')),
          content: SingleChildScrollView(child: Text(speech)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(context.tr('Annuler')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(context.tr('Remplacer')),
            ),
          ],
        ),
      );
      if (!mounted || replace != true || owner != expenses?.userId) return;
    }
    _descriptionDebounce?.cancel();
    setState(() {
      _amountController.text = draft.amount ?? '';
      _descriptionController.text = draft.note;
      if (!_categoryManual) {
        _selectedCategory = draft.category ?? _defaultCategory;
      }
      if (draft.date != null) _selectedDate = draft.date!;
      _rememberRule = false;
      _ruleKeyword = '';
      _result = null;
      _voiceFeedback = draft.amount == null
          ? 'Montant incertain. Saisissez le montant en MAD.'
          : 'Vérifiez le montant, la catégorie et la date avant d’enregistrer.';
    });
  }

  void _onDescriptionChanged(String value) {
    _descriptionDebounce?.cancel();
    final text = value.trim();

    setState(() {
      _result = null;
      _rememberRule = false;
      _ruleKeyword = '';
    });
    if (text.isEmpty) {
      if (!_categoryManual) _selectedCategory = _defaultCategory;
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
      _result = null;
      _rememberRule = false;
      _ruleKeyword = '';
    });
  }

  void _markCategoryManual() {
    Scrollable.ensureVisible(
      _gridKey.currentContext!,
      curve: AppMotion.enter,
      duration: AppMotion.duration(context),
    );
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
    final pickedDate = await pickExpenseDate(context, _selectedDate);

    if (mounted && pickedDate != null) {
      setState(() {
        _selectedDate = pickedDate;
      });
      field.didChange(pickedDate);
    }
  }

  Future<void> _saveExpense() async {
    // Ignore les clics suivants tant que l'enregistrement est en cours.
    if (_saving) return;
    if (_scanSession != null &&
        context.read<PhotoExpenseProvider?>()?.scanSession != _scanSession) {
      return;
    }
    final scan = widget.scan;
    if (scan != null &&
        context.read<PhotoExpenseProvider?>()?.owns(scan) == false) {
      return;
    }

    // N'enregistre rien tant que les champs du formulaire ne sont pas valides.
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      setState(() => _submitted = true);
      Scrollable.ensureVisible(
        invalid.first.context,
        curve: AppMotion.enter,
        duration: AppMotion.duration(context),
        alignment: .15,
      );
      return;
    }
    final pendingSuggestion = _descriptionDebounce?.isActive == true;
    _descriptionDebounce?.cancel();
    final note = _descriptionController.text.trim();
    if (note.isNotEmpty &&
        !_categoryManual &&
        _result == null &&
        pendingSuggestion) {
      final category = classify(
        note,
        _rulesProvider(context)?.rules ?? const <CategoryRule>[],
      ).category;
      if (AppCategory.names.contains(category)) _selectedCategory = category;
    }

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);

    // Accepte aussi la virgule comme séparateur décimal.
    final amount = double.parse(
      _amountController.text.trim().replaceAll(',', '.'),
    );

    // read récupère le provider sans écouter ses changements dans ce formulaire.
    final provider = context.read<ExpenseProvider>();
    final messenger = ScaffoldMessenger.of(context);

    if (_isEditing &&
        !widget.returnDraft &&
        !provider.all.any((item) => item.id == widget.expense!.id)) {
      setState(() => _saving = false);
      messenger.showSnackBar(
        SnackBar(content: Text(context.tr('Cette dépense n’existe plus.'))),
      );
      return;
    }
    final expense = Expense(
      // Garde l'identifiant en modification, sinon en crée un nouveau.
      id:
          widget.expense?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      description: note.isEmpty ? _selectedCategory : note,
      amountMad: amount,
      date: _selectedDate,
      category: _selectedCategory,
    );

    if (!widget.returnDraft) {
      try {
        await provider.commit(before: widget.expense, after: expense);
      } catch (_) {
        if (!mounted) return;
        setState(() => _saving = false);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Enregistrement impossible. Vérifiez la dépense et réessayez.',
              ),
            ),
          ),
        );
        return;
      }
      if (!mounted) return;
      final bills = context.read<RecurringProvider?>();
      if (bills != null && bills.ready && !bills.busy) {
        final matches = bills.upcoming
            .where((d) => bills.candidates(d).any((e) => e.id == expense.id))
            .toList();
        if (matches.isNotEmpty) {
          final due = await showDialog<BillDue>(
            context: context,
            builder: (dialog) => AlertDialog(
              scrollable: true,
              title: Text(context.tr('Lier cette dépense à une échéance ?')),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.tr(
                      'La dépense est enregistrée. Lier le paiement retire la charge à payer sans ajouter de dépense.',
                    ),
                  ),
                  for (final item in matches)
                    ListTile(
                      leading: const Icon(Icons.link),
                      title: Text(item.bill.name),
                      subtitle: Text(
                        '${formatDate(item.date)} · ${formatMad(item.bill.amount)}',
                      ),
                      onTap: () => Navigator.pop(dialog, item),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog),
                  child: Text(context.tr('Ne pas lier')),
                ),
              ],
            ),
          );
          if (!mounted) return;
          if (due != null) {
            try {
              await bills.link(due, expense);
            } catch (_) {
              if (!mounted) return;
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    context.tr(
                      'Dépense enregistrée. Liaison impossible, vérifiez vos échéances.',
                    ),
                  ),
                ),
              );
            }
            if (!mounted) return;
          }
        }
      }
    }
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

    if (widget.returnDraft) {
      Navigator.pop(context, expense);
      return;
    }
    AppMotion.feedback(context, confirm: true);
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(content: Text(context.tr('Dépense enregistrée'))),
      snackBarAnimationStyle: AppMotion.overlay(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photos = context.watch<PhotoExpenseProvider?>();
    final scan = widget.scan;
    if ((_scanSession != null && photos?.scanSession != _scanSession) ||
        (scan != null && photos != null && !photos.owns(scan))) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.tr('Session terminée'))),
      );
    }
    final id = widget.expense?.id;

    final theme = Theme.of(context);
    final save = ElevatedButton(
      onPressed: _saving ? null : _saveExpense,
      child: _saving
          ? Semantics(
              liveRegion: true,
              child: Text(context.tr('Enregistrement en cours…')),
            )
          : Text(
              scan != null
                  ? context.tr('Enregistrer')
                  : _isEditing
                  ? context.tr('Enregistrer les modifications')
                  : context.tr('Enregistrer la dépense'),
              textAlign: TextAlign.center,
            ),
    );
    return PopScope(
      canPop: !_saving && !_changed,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _confirmExit();
      },
      child: AbsorbPointer(
        absorbing: _saving,
        child: Scaffold(
          appBar: brandBar(
            context,
            scan != null
                ? context.tr('Vérifier la dépense')
                : _isEditing
                ? context.tr('Modifier la dépense')
                : context.tr('Nouvelle dépense'),
            actions: [
              if (!_isEditing && supportsVoice)
                IconButton(
                  tooltip: context.tr('Dicter une dépense'),
                  onPressed: _dictate,
                  icon: const Icon(Icons.mic_rounded),
                ),
            ],
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, bounds) {
                final pinSave =
                    bounds.maxHeight >=
                    MediaQuery.textScalerOf(context).scale(230);
                final fields = SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: pageInsets(context, bottom: kSpace8),
                  child: FocusTraversalGroup(
                    policy: OrderedTraversalPolicy(),
                    child: Form(
                      key: _formKey,
                      onChanged: () => setState(() {}),
                      autovalidateMode: _submitted
                          ? AutovalidateMode.onUserInteraction
                          : AutovalidateMode.disabled,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FocusTraversalOrder(
                            order: const NumericFocusOrder(1),
                            child: ExpenseAmountInput(
                              controller: _amountController,
                              autofocus: !_isEditing && !widget.startVoice,
                            ),
                          ),
                          if (_voiceFeedback != null)
                            Padding(
                              padding: const EdgeInsets.only(top: kSpace8),
                              child: Text(
                                context.tr(_voiceFeedback!),
                                style: theme.textTheme.bodySmall,
                                semanticsLabel: context.tr(_voiceFeedback!),
                              ),
                            ),
                          const SizedBox(height: kSpace12),
                          Text(
                            context.tr('Catégorie'),
                            key: _gridKey,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: kSpace12),
                          FocusTraversalOrder(
                            order: const NumericFocusOrder(3),
                            child: CategoryPickerGrid(
                              categories: _categories,
                              selected: _selectedCategory,
                              onChanged: (name) {
                                FocusScope.of(context).unfocus();
                                setState(() {
                                  _selectedCategory = name;
                                  _categoryManual = true;
                                  _rememberRule = false;
                                  _ruleKeyword = '';
                                });
                              },
                            ),
                          ),
                          const SizedBox(height: kSpace16),
                          FocusTraversalOrder(
                            order: const NumericFocusOrder(2),
                            child: TextFormField(
                              key: const ValueKey('expense-description'),
                              controller: _descriptionController,
                              onChanged: _onDescriptionChanged,
                              decoration: InputDecoration(
                                suffixIcon: _isEditing && supportsVoice
                                    ? IconButton(
                                        tooltip: context.tr('Dicter la note'),
                                        onPressed: _dictate,
                                        icon: const Icon(Icons.mic_none),
                                      )
                                    : null,
                                labelText: context.tr('Note (facultative)'),
                                hintText: context.tr('Ex. Courses du marché'),
                                hintMaxLines: 3,
                                prefixIcon: const Icon(Icons.edit_note_rounded),
                                errorMaxLines: 8,
                              ),
                              validator: (value) => context.validation(
                                Validators.validateDescription(value),
                              ),
                            ),
                          ),
                          AnimatedSize(
                            curve: AppMotion.enter,
                            duration: AppMotion.duration(context),
                            alignment: Alignment.topCenter,
                            child: _result == null
                                ? const SizedBox.shrink()
                                : Padding(
                                    padding: const EdgeInsets.only(
                                      top: kSpace12,
                                    ),
                                    child: Reveal(
                                      child: AiSuggestionBanner(
                                        result: _result!,
                                        onAccept: _acceptSuggestion,
                                        onChange: _markCategoryManual,
                                      ),
                                    ),
                                  ),
                          ),
                          const SizedBox(height: kSpace12),
                          FormField<DateTime>(
                            key: ValueKey(_selectedDate),
                            initialValue: _selectedDate,
                            validator: Validators.validateDate,
                            builder: (field) => InkWell(
                              onTap: () => _selectDate(field),
                              child: InputDecorator(
                                decoration: InputDecoration(
                                  labelText: context.tr('Date'),
                                  errorMaxLines: 6,
                                  prefixIcon: const Icon(Icons.calendar_today),
                                  errorText: field.errorText,
                                ),
                                child: Reveal(
                                  key: ValueKey(_selectedDate),
                                  distance: 3,
                                  child: Text(
                                    !_isEditing &&
                                            DateUtils.isSameDay(
                                              _selectedDate,
                                              DateTime.now(),
                                            )
                                        ? context.tr('Aujourd’hui')
                                        : formatDate(_selectedDate),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: kSpace16),
                          if (_showRememberRule) ...[
                            const SizedBox(height: kSpace8),
                            RememberRuleOption(
                              key: ValueKey(
                                suggestedRuleKeyword(
                                  _descriptionController.text,
                                ),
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
                          if (scan != null) ScanDetails(scan),
                          if (id != null &&
                              photos?.meta(id)?.status == ScanStatus.autoSaved)
                            TextButton.icon(
                              onPressed: () => photos!.confirm(id),
                              icon: const Icon(Icons.verified_outlined),
                              label: Text(context.tr('Marquer comme vérifié')),
                            ),

                          if (photos?.enabled == true && !widget.returnDraft)
                            OutlinedButton.icon(
                              onPressed: () => openScanner(context),
                              icon: const Icon(Icons.document_scanner_outlined),
                              label: Text(context.tr('Scanner un ticket')),
                            ),
                          if (scan != null)
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: Text(context.tr('Annuler')),
                            ),
                          if (!pinSave) ...[
                            const SizedBox(height: kSpace12),
                            save,
                          ],
                        ],
                      ),
                    ),
                  ),
                );
                if (!pinSave) return fields;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Flexible(child: fields),
                    Padding(
                      padding: pageInsets(context, bottom: kSpace12),
                      child: save,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
