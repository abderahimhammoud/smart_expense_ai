import '../widgets/settings_action.dart';
import '../theme/app_motion.dart';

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
      animationStyle: AppMotion.overlay(context),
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
      appBar: brandBar(context, 'Réglages du Coach'),
      body: ListView(
        padding: pageInsets(context),
        children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.devices_rounded),
                  SizedBox(height: 8),
                  Text(
                    'Sur cet appareil',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Les charges, leur suivi, les préférences de conseils et le suivi des alertes quotidiennes sont partagés entre les comptes.',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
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
                      ConfirmAction(
                        compact: true,
                        label: 'Supprimer ${c.name}',
                        question: 'Supprimer la charge ?',
                        detail:
                            'La charge « ${c.name} » et son suivi seront retirés du Coach. Vos dépenses resteront intactes.',
                        action: 'Supprimer',
                        onConfirm: () => settings.remove(c.id),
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
            'Confidentialité',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            coach.online
                ? 'Questions en ligne via OpenAI. Désactivez le mode en ligne depuis le coach.'
                : 'Mode hors ligne · Les conseils et les calculs restent sur cet appareil.',
          ),
          ConfirmAction(
            label: 'Effacer les données du coach',
            question: 'Effacer les données du coach ?',
            detail: 'Les charges, les préférences et les messages de cet appareil seront supprimés. Vos dépenses et budgets seront conservés.',
            action: 'Effacer',
            onConfirm: coach.clear,
          ),
        ],
      ),
    );
  }
}
