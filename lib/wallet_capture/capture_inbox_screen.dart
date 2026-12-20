import '../language.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/models/expense_draft.dart';
import 'package:smart_expense_ai/routes.dart';
import 'package:smart_expense_ai/utils/formatters.dart';
import 'package:smart_expense_ai/widgets/brand.dart';

import 'capture_provider.dart';
import 'models.dart';

class AiBadge extends StatelessWidget {
  const AiBadge.simulation({super.key});
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(Icons.rule, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 8),
      Expanded(child: Text(context.tr('Extrait par règles locales'))),
    ],
  );
}

class CaptureInboxScreen extends StatelessWidget {
  const CaptureInboxScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.watch<CaptureProvider>();
    final items = p.items;
    return Scaffold(
      appBar: brandBar(context, context.tr('Paiements capturés')),
      body: ListView.builder(
        padding: pageInsets(context),
        itemCount: items.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Column(
              children: [
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: AiBadge.simulation(),
                  ),
                ),
                const SizedBox(height: 16),
                if (items.isEmpty) ...[
                  const SizedBox(height: 32),
                  Icon(
                    Icons.inbox_outlined,
                    size: 56,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(context.tr('Aucun paiement capturé.')),
                ],
                if (p.failed)
                  Text(
                    context.tr(
                      'Opération impossible. Vérifiez le montant et réessayez.',
                    ),
                  ),
              ],
            );
          }
          final item = items[i - 1];
          final event = item.event;
          final added = item.expenseId != null;
          final linked = added
              ? p.expenses.all.where((e) => e.id == item.expenseId).firstOrNull
              : null;
          final draft = linked ?? p.draft(event);
          final label = switch (item.status) {
            CaptureStatus.autoAdded => context.tr('Ajouté'),
            CaptureStatus.accepted => context.tr('Ajouté · Vérifié'),
            CaptureStatus.pendingReview => context.tr('À vérifier'),
            CaptureStatus.rejected => context.tr('Refusé'),
            CaptureStatus.duplicate => context.tr('Doublon'),
          };
          final type = switch (event.type) {
            PaymentEventType.payment => context.tr('Paiement'),
            PaymentEventType.refund => context.tr('Remboursement'),
            PaymentEventType.withdrawal => context.tr('Retrait'),
          };
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        draft.description,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Chip(label: Text(label)),
                    ],
                  ),
                  Text(
                    formatMad(draft.amountMad),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    '$type · ${formatDate(event.time)} · ${defaultWallets[event.sourcePackage] ?? event.sourcePackage}',
                  ),
                  if (event.currency != 'MAD')
                    Text(
                      '${event.amount} ${event.currency} · ${context.tr('Taux indicatif')}',
                    ),
                  if (added && linked == null)
                    Text(context.tr('Dépense supprimée')),
                  if (!item.reviewed && (!added || linked != null)) ...[
                    if (event.type != PaymentEventType.payment)
                      Text(context.tr('Accepter crée une dépense positive.')),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton.tonal(
                          onPressed: () => p.review(item),
                          child: Text(
                            context.tr(
                              added ? 'Marquer comme vérifié' : 'Accepter',
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            final result = await Navigator.pushNamed<Expense>(
                              context,
                              Routes.form,
                              arguments: ExpenseDraft(draft),
                            );
                            if (result != null) {
                              await p.review(item, edited: result);
                            }
                          },
                          child: Text(context.tr('Modifier')),
                        ),
                        TextButton(
                          onPressed: () => p.review(item, reject: true),
                          child: Text(
                            context.tr(added ? 'Annuler' : 'Refuser'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
