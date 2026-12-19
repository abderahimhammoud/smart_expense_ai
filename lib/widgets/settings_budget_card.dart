import '../language.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/budget_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'settings_action.dart';

Future<void> openMonthlyBudget(BuildContext context) {
  final month = monthKey(DateTime.now());
  final provider = context.read<BudgetProvider>();
  return openSettingsSheet(
    context,
    _BudgetEditor(
      month: month,
      amount: provider.infoFor(month, 0).limit,
      provider: provider,
    ),
  );
}

class SettingsBudgetCard extends StatelessWidget {
  const SettingsBudgetCard({super.key});
  @override
  Widget build(BuildContext context) {
    final month = monthKey(DateTime.now());
    final provider = context.watch<BudgetProvider>();
    final amount = provider.infoFor(month, 0).limit;
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const CircleAvatar(
              child: Icon(Icons.account_balance_wallet_outlined),
            ),
            title: Text(context.tr('Budget mensuel')),
            subtitle: Text(context.month(monthLabel(month))),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              amount == null
                  ? context.tr('Aucun budget défini')
                  : formatMad(amount),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          TextButton(
            onPressed: () => openMonthlyBudget(context),
            child: Text(
              amount == null
                  ? context.tr('Définir le budget')
                  : context.tr('Modifier le budget'),
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetEditor extends StatefulWidget {
  const _BudgetEditor({
    required this.month,
    required this.amount,
    required this.provider,
  });
  final String month;
  final double? amount;
  final BudgetProvider provider;
  @override
  State<_BudgetEditor> createState() => _BudgetEditorState();
}

class _BudgetEditorState extends State<_BudgetEditor> {
  final form = GlobalKey<FormState>();
  late final String? owner;
  late final controller = TextEditingController(
    text: widget.amount?.toString().replaceAll('.', ',') ?? '',
  );
  bool closing = false;
  @override
  void initState() {
    super.initState();
    owner = widget.provider.userId;
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  bool canSave() {
    if (closing || ModalRoute.of(context)?.isCurrent != true) return false;
    if (owner != widget.provider.userId ||
        widget.month != monthKey(DateTime.now())) {
      Navigator.pop(context);
      return false;
    }
    closing = true;
    return true;
  }

  void save() {
    if (form.currentState!.validate() && canSave()) {
      widget.provider.setLimit(
        widget.month,
        double.parse(controller.text.trim().replaceAll(',', '.')),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
    key: form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context
              .tr('Budget de {month}')
              .replaceAll('{month}', context.month(monthLabel(widget.month))),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: kSpace20),
        TextFormField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => save(),
          decoration: InputDecoration(
            labelText: context.tr('Montant'),
            hintText: '0,00',
            suffixText: 'MAD',
            errorMaxLines: 8,
          ),
          validator: (v) => context
              .validation(Validators.validateAmount(v))
              ?.replaceAll(' DH', ' MAD'),
        ),
        const SizedBox(height: kSpace16),
        FilledButton(onPressed: save, child: Text(context.tr('Enregistrer'))),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr('Annuler')),
        ),
        if (widget.amount != null)
          ConfirmAction(
            label: context.tr('Supprimer le budget'),
            question: context.tr('Supprimer ce budget ?'),
            detail: context
                .tr(
                  'La limite de {month} sera supprimée. Vos dépenses et les autres mois seront conservés.',
                )
                .replaceAll('{month}', context.month(monthLabel(widget.month))),
            action: context.tr('Supprimer'),
            onConfirm: () {
              if (canSave()) {
                widget.provider.delete(widget.month);
                Navigator.pop(context);
              }
            },
          ),
      ],
    ),
  );
}
