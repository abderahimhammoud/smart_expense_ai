import '../language.dart';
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
        title: Text(context.tr('Charge fixe')),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: name,
                decoration: InputDecoration(labelText: context.tr('Nom')),
                validator: (s) => normalize(s ?? '').isEmpty
                    ? context.tr('Indiquez un nom')
                    : null,
                onChanged: (s) => name = s.trim(),
              ),
              TextFormField(
                initialValue: amount,
                decoration: InputDecoration(
                  labelText: context.tr('Montant'),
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
                      : context.tr('Indiquez un montant positif');
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(context.tr('Annuler')),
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
            child: Text(context.tr('Enregistrer')),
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
      appBar: brandBar(context, context.tr('Réglages du Coach')),
      body: ListView(
        padding: pageInsets(context),
        children: [
          Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.devices_rounded),
                  SizedBox(height: 8),
                  Text(
                    context.tr('Sur cet appareil'),
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    context.tr(
                      'Ces charges et préférences sont propres à ce profil sur cet appareil.',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            context.tr('Charges fixes'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            context.tr(
              'Une dépense contenant le nom de la charge suffit à la reconnaître. Cochez les autres charges déjà payées ce mois-ci.',
            ),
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
                        tooltip: fillMessage(context.tr('Modifier {0}'), [
                          c.name,
                        ]),
                        onPressed: () => _edit(context, c),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      ConfirmAction(
                        compact: true,
                        label: fillMessage(context.tr('Supprimer {0}'), [
                          c.name,
                        ]),
                        question: context.tr('Supprimer la charge ?'),
                        detail: fillMessage(
                          context.tr(
                            'La charge « {0} » et son suivi seront retirés du Coach. Vos dépenses resteront intactes.',
                          ),
                          [c.name],
                        ),
                        action: context.tr('Supprimer'),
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
            label: Text(context.tr('Ajouter une charge')),
            onPressed: () => _edit(context),
          ),
          const Divider(height: 32),
          SwitchListTile.adaptive(
            title: Text(context.tr('Alertes du Coach')),
            subtitle: Text(
              context.tr(
                'Une alerte par jour et par profil si vous dépassez le budget du jour ou atteignez un seuil par catégorie.',
              ),
            ),
            value: settings.alertsEnabled,
            onChanged: settings.enableAlerts,
          ),
          Text(
            context.tr('Confidentialité'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            coach.online
                ? context.tr(
                    'Questions en ligne via OpenAI. Désactivez le mode en ligne depuis le coach.',
                  )
                : context.tr(
                    'Mode hors ligne · Les conseils et les calculs restent sur cet appareil.',
                  ),
          ),
          ConfirmAction(
            label: context.tr('Effacer les données du coach'),
            question: context.tr('Effacer les données du coach ?'),
            detail: context.tr(
              'Les charges, les préférences et les messages de cet appareil seront supprimés. Vos dépenses et budgets seront conservés.',
            ),
            action: context.tr('Effacer'),
            onConfirm: coach.clear,
          ),
        ],
      ),
    );
  }
}
