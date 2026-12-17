import 'package:flutter/material.dart';

import '../widgets/brand.dart';

import 'package:provider/provider.dart';
import 'package:smart_expense_ai/coach/models.dart';
import 'package:smart_expense_ai/coach/provider.dart';
import 'package:smart_expense_ai/coach/settings.dart';
import 'package:smart_expense_ai/services/classifier_service.dart';
import 'package:smart_expense_ai/utils/formatters.dart';

class CoachSettingsScreen extends StatelessWidget {
  const CoachSettingsScreen({super.key});
  Future<void> _edit(BuildContext context, [FixedCost? existing]) async {
    final settings = context.read<CoachSettingsProvider>();
    final form = GlobalKey<FormState>();
    String name = existing?.name ?? '';
    String amount = existing?.amountMad.toString() ?? '';
    final result = await showDialog<FixedCost>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Charge fixe'),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: name,
                decoration: const InputDecoration(labelText: 'Nom'),
                validator: (s) =>
                    normalize(s ?? '').isEmpty ? 'Indiquez un nom' : null,
                onChanged: (s) => name = s.trim(),
              ),
              TextFormField(
                initialValue: amount,
                decoration: const InputDecoration(
                  labelText: 'Montant',
                  suffixText: 'MAD',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (s) => amount = s.replaceAll(',', '.'),
                validator: (_) {
                  final n = double.tryParse(amount);
                  return n != null && n.isFinite && n > 0
                      ? null
                      : 'Indiquez un montant positif';
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(
                  dialog,
                  FixedCost(
                    existing?.id ??
                        DateTime.now().microsecondsSinceEpoch.toString(),
                    name,
                    double.parse(amount),
                  ),
                );
              }
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    if (result != null) await settings.put(result);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<CoachSettingsProvider>();
    final coach = context.watch<CoachProvider>();
    final month = monthKey(coach.context.now);
    return Scaffold(
      appBar: brandBar(context, 'Coach budgétaire'),
      body: ListView(
        padding: pageInsets(context),
        children: [
          Text('Charges fixes', style: Theme.of(context).textTheme.titleLarge),
          const Text(
            'Une dépense contenant le nom de la charge suffit à la reconnaître. Cochez les autres charges déjà payées ce mois-ci.',
          ),
          const SizedBox(height: 16),
          for (final c in settings.costs)
            Card(
              child: Column(
                children: [
                  CheckboxListTile(
                    value: settings.paidFor(month).contains(c.id),
                    onChanged: (v) => settings.setPaid(c.id, month, v == true),
                    title: Text(c.name),
                    subtitle: Text(formatMad(c.amountMad)),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton(
                        tooltip: 'Modifier ${c.name}',
                        onPressed: () => _edit(context, c),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        tooltip: 'Supprimer ${c.name}',
                        onPressed: () => settings.remove(c.id),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Ajouter une charge'),
            onPressed: () => _edit(context),
          ),
          const Divider(height: 32),
          Text(
            coach.online
                ? 'Questions en ligne via OpenAI. Désactivez le mode en ligne depuis le coach.'
                : 'Mode hors ligne · Les conseils et les calculs restent sur cet appareil.',
          ),
          TextButton(
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialog) => AlertDialog(
                  title: const Text('Effacer les données du coach ?'),
                  content: const Text(
                    'Les charges, les préférences et les messages seront supprimés. Vos dépenses et budgets seront conservés.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: const Text('Annuler'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: const Text('Effacer'),
                    ),
                  ],
                ),
              );
              if (confirmed == true && context.mounted) {
                await coach.clear();
              }
            },
            child: const Text('Effacer les données du coach'),
          ),
        ],
      ),
    );
  }
}
