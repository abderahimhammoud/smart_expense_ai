import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/budget_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'settings_action.dart';

class SettingsBudgetCard extends StatelessWidget {
  const SettingsBudgetCard({super.key});
  @override
  Widget build(BuildContext context) {
    final month = monthKey(DateTime.now());
    final provider = context.watch<BudgetProvider>();
    final amount = provider.infoFor(month, 0).limit;
    final theme = Theme.of(context), c = theme.colorScheme;
    return Card(
      color: c.primary,
      child: Padding(
        padding: const EdgeInsets.all(kSpace20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Budget mensuel',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: c.onPrimary,
                  ),
                ),
                Icon(Icons.account_balance_wallet_outlined, color: c.onPrimary),
              ],
            ),
            Text(
              monthLabel(month),
              style: theme.textTheme.bodyMedium?.copyWith(color: c.onPrimary),
            ),
            const SizedBox(height: kSpace16),
            AnimatedSwitcher(
              duration: AppMotion.duration(context),
              child: Align(
                key: ValueKey(amount),
                alignment: Alignment.centerLeft,
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    amount == null ? 'Aucun budget défini' : formatMad(amount),
                    style:
                        (amount == null
                                ? theme.textTheme.titleLarge
                                : theme.textTheme.displaySmall)
                            ?.copyWith(color: c.onPrimary),
                  ),
                ),
              ),
            ),
            const SizedBox(height: kSpace16),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: c.onPrimary,
                foregroundColor: c.primary,
              ),
              onPressed: () => openSettingsSheet(
                context,
                _BudgetEditor(month: month, amount: amount, provider: provider),
              ),
              child: Text(
                amount == null ? 'Définir le budget' : 'Modifier le budget',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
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
          'Budget de ${monthLabel(widget.month)}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: kSpace20),
        TextFormField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => save(),
          decoration: const InputDecoration(
            labelText: 'Montant',
            hintText: '0,00',
            suffixText: 'MAD',
            errorMaxLines: 8,
          ),
          validator: (v) =>
              Validators.validateAmount(v)?.replaceAll(' DH', ' MAD'),
        ),
        const SizedBox(height: kSpace16),
        FilledButton(onPressed: save, child: const Text('Enregistrer')),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        if (widget.amount != null)
          ConfirmAction(
            label: 'Supprimer le budget',
            question: 'Supprimer ce budget ?',
            detail:
                'La limite de ${monthLabel(widget.month)} sera supprimée. Vos dépenses et les autres mois seront conservés.',
            action: 'Supprimer',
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
