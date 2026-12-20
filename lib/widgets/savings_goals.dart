import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../language.dart';
import '../models/savings_goal.dart';
import '../providers/budget_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'settings_action.dart';

class GoalsButton extends StatelessWidget {
  const GoalsButton({super.key, this.asTile = false});
  final bool asTile;
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BudgetProvider>();
    final open = provider.loaded
        ? () => openSettingsSheet(
            context,
            _Goals(provider: provider, owner: provider.userId),
          )
        : null;
    const icon = Icon(Icons.savings_outlined);
    final label = Text(context.tr('Objectifs d’épargne'));
    if (asTile) {
      return ListTile(
        leading: icon,
        title: label,
        trailing: const Icon(Icons.chevron_right),
        onTap: open,
      );
    }
    return TextButton.icon(icon: icon, label: label, onPressed: open);
  }
}

class _Goals extends StatelessWidget {
  const _Goals({required this.provider, required this.owner});
  final BudgetProvider provider;
  final String? owner;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: provider,
    builder: (context, _) {
      if (provider.userId != owner) return Text(context.tr('Session terminée'));
      final theme = Theme.of(context);
      void edit({SavingsGoal? goal, bool add = false}) {
        openSettingsSheet(
          context,
          _Editor(provider: provider, owner: owner, goal: goal, add: add),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('Objectifs d’épargne'),
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: context.tr('Fermer'),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          Text(
            context.tr(
              'Suivez vos économies sur cet appareil. Les montants saisis ne modifient ni vos dépenses ni votre budget.',
            ),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: kSpace16),
          FilledButton.icon(
            onPressed: () => edit(),
            icon: const Icon(Icons.add),
            label: Text(context.tr('Nouvel objectif')),
          ),
          for (final goal in provider.goals) ...[
            const SizedBox(height: kSpace12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(kSpace16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: goal.reached
                              ? AppColors.lime
                              : AppColors.ai,
                          child: Icon(
                            goal.reached ? Icons.check : Icons.savings_outlined,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(width: kSpace12),
                        Expanded(
                          child: Text(
                            goal.name,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: context.tr('Modifier l’objectif'),
                          onPressed: () => edit(goal: goal),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      ],
                    ),
                    const SizedBox(height: kSpace12),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: kSpace8,
                      children: [
                        Text(
                          '${formatMad(goal.saved / 100)} / ${formatMad(goal.target / 100)}',
                        ),
                        Text(
                          '${goal.reached ? 100 : goal.saved * 100 ~/ goal.target} %',
                          style: theme.textTheme.titleSmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: kSpace8),
                    LinearProgressIndicator(
                      value: (goal.saved / goal.target).clamp(0, 1),
                      minHeight: 8,
                      borderRadius: AppRadii.small,
                      color: theme.colorScheme.budgetSuccess,
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest,
                    ),
                    const SizedBox(height: kSpace8),
                    if (goal.reached)
                      Text(
                        context.tr('Objectif atteint'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.colorScheme.budgetSuccess,
                        ),
                      )
                    else ...[
                      Text(
                        '${context.tr("Reste")} · ${formatMad(goal.remaining / 100)}',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: kSpace8),
                      OutlinedButton.icon(
                        onPressed: () => edit(goal: goal, add: true),
                        icon: const Icon(Icons.add),
                        label: Text(context.tr('Ajouter une épargne')),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _Editor extends StatefulWidget {
  const _Editor({
    required this.provider,
    required this.owner,
    required this.goal,
    required this.add,
  });
  final BudgetProvider provider;
  final String? owner;
  final SavingsGoal? goal;
  final bool add;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  final form = GlobalKey<FormState>();
  late String name = widget.goal?.name ?? '';
  int target = 0, saved = 0;
  bool busy = false, failed = false;
  String? price(int? cents) => cents == null
      ? null
      : (cents / 100).toStringAsFixed(2).replaceAll('.', ',');
  int? parse(String? text) {
    final raw = (text ?? '').trim().replaceAll(',', '.');
    if (!RegExp(r'^\d{1,10}([.]\d{1,2})?$').hasMatch(raw)) return null;
    return (double.parse(raw) * 100).round();
  }

  Widget amount(
    String label,
    int? initial,
    ValueChanged<int> assign, {
    bool optional = false,
  }) => TextFormField(
    initialValue: price(initial),
    enabled: !busy,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(
      labelText: context.tr(label),
      suffixText: 'MAD',
      errorMaxLines: 6,
    ),
    validator: (raw) {
      if (optional && (raw ?? '').trim().isEmpty) return null;
      final n = parse(raw);
      return n == null || (!optional && n == 0)
          ? context.tr(
              'Indiquez un montant valide avec deux décimales maximum.',
            )
          : null;
    },
    onSaved: (raw) => assign(parse(raw) ?? 0),
  );

  Future<void> submit({bool remove = false}) async {
    if (busy || ModalRoute.of(context)?.isCurrent != true) return;
    final provider = widget.provider;
    if (widget.owner != provider.userId) {
      Navigator.pop(context);
      return;
    }
    if (!remove) {
      if (!form.currentState!.validate()) return;
      form.currentState!.save();
    }
    final original = widget.goal;
    setState(() => busy = true);
    try {
      if (remove) {
        await provider.deleteGoal(original!.id);
      } else {
        await provider.saveGoal(
          SavingsGoal(
            id:
                original?.id ??
                DateTime.now().microsecondsSinceEpoch.toString(),
            name: name.trim(),
            target: widget.add ? original!.target : target,
            saved: widget.add ? original!.saved + saved : saved,
          ),
        );
      }
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final original = widget.goal;
    return Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.add
                ? original!.name
                : context.tr(
                    original == null
                        ? 'Nouvel objectif'
                        : 'Modifier l’objectif',
                  ),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: kSpace16),
          if (widget.add)
            amount('Ajouter une épargne', null, (v) => saved = v)
          else ...[
            TextFormField(
              initialValue: name,
              enabled: !busy,
              maxLength: 60,
              decoration: InputDecoration(
                labelText: context.tr('Nom de l’objectif'),
                errorMaxLines: 4,
              ),
              validator: (v) => (v ?? '').trim().isEmpty
                  ? context.tr('Donnez un nom à votre objectif.')
                  : null,
              onSaved: (v) => name = v!,
            ),
            const SizedBox(height: kSpace8),
            amount('Montant cible', original?.target, (v) => target = v),
            const SizedBox(height: kSpace12),
            amount(
              'Déjà épargné',
              original?.saved,
              (v) => saved = v,
              optional: true,
            ),
          ],
          const SizedBox(height: kSpace16),
          if (failed)
            Text(context.tr('Impossible de terminer cette action. Réessayez.')),
          FilledButton(
            onPressed: busy ? null : submit,
            child: Text(context.tr(widget.add ? 'Ajouter' : 'Enregistrer')),
          ),
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: Text(context.tr('Annuler')),
          ),
          if (original != null && !widget.add && !busy)
            ConfirmAction(
              label: context.tr('Supprimer l’objectif'),
              question: context.tr('Supprimer cet objectif ?'),
              detail: original.name,
              action: context.tr('Supprimer'),
              onConfirm: () => submit(remove: true),
            ),
        ],
      ),
    );
  }
}
