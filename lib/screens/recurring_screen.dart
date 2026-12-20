import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../language.dart';
import '../models/app_category.dart';
import '../providers/recurring_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/input_normalization.dart';
import '../utils/validators.dart';
import '../widgets/brand.dart';
import '../widgets/empty_state.dart';
import '../widgets/settings_action.dart';

String _when(BuildContext context, BillDue due, DateTime today) {
  final days = due.daysFrom(today);
  return switch (days) {
    < 0 => '${context.tr("En retard")} · ${formatDate(due.date)}',
    0 => context.tr('Aujourd’hui'),
    1 => context.tr('Demain'),
    _ => formatDate(due.date),
  };
}

class UpcomingBills extends StatelessWidget {
  const UpcomingBills({super.key});
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RecurringProvider?>();
    if (provider == null || !provider.ready || !provider.expenses.loaded) {
      return const SizedBox.shrink();
    }
    final soon = provider.upcoming
        .where((e) => e.daysFrom(provider.today) <= 3)
        .toList();
    if (soon.isEmpty) return const SizedBox.shrink();
    final first = soon.first;
    final overdue = soon.where((e) => e.date.isBefore(provider.today)).length;
    final label = overdue > 0
        ? context.tr('En retard')
        : context.tr('Échéances proches');
    final date = overdue > 0
        ? formatDate(first.date)
        : _when(context, first, provider.today);
    return Padding(
      padding: const EdgeInsets.only(top: kSpace12),
      child: Card(
        child: SettingsAction(
          icon: Icons.event_repeat_rounded,
          title: '$label · ${overdue > 0 ? overdue : soon.length}',
          detail: '${first.bill.name} · ${formatMad(first.bill.amount)}\n$date',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const RecurringScreen()),
          ),
        ),
      ),
    );
  }
}

class RecurringScreen extends StatelessWidget {
  const RecurringScreen({super.key});
  Future<void> _run(
    BuildContext context,
    Future<void> Function() action, {
    String? success,
    String error = 'Impossible de terminer cette action. Réessayez.',
  }) async {
    final provider = context.read<RecurringProvider>();
    final owner = provider.expenses.userId;
    String? message = success;
    try {
      await action();
    } catch (_) {
      message = error;
    }
    if (context.mounted &&
        owner == provider.expenses.userId &&
        message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.tr(message))));
    }
  }

  Future<void> _edit(
    BuildContext context,
    RecurringProvider provider, [
    MonthlyBill? bill,
  ]) async {
    final owner = provider.expenses.userId;
    final result = await showDialog<MonthlyBill>(
      context: context,
      animationStyle: AppMotion.overlay(context),
      builder: (_) => _Editor(bill, provider.today),
    );
    if (context.mounted &&
        result != null &&
        provider.expenses.userId == owner) {
      await _run(context, () => provider.put(result));
    }
  }

  Future<void> _record(
    BuildContext context,
    RecurringProvider provider,
    BillDue due,
  ) async {
    final matches = provider.candidates(due);
    final choice = await showDialog<int>(
      context: context,
      animationStyle: AppMotion.overlay(context),
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(
          context.tr(
            matches.isEmpty
                ? 'Enregistrer ce paiement ?'
                : 'Paiement déjà saisi ?',
          ),
        ),
        content: matches.isEmpty
            ? Text(
                '${due.bill.name} · ${formatMad(due.bill.amount)}\n${context.tr("Échéance")} · ${formatDate(due.date)}\n\n${context.tr("Une dépense sera ajoutée à la date du jour. Aucun débit réel.")}',
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${due.bill.name} · ${formatDate(due.date)}'),
                  Text(
                    context.tr(
                      'Sélectionnez une dépense pour la lier sans ajouter de montant.',
                    ),
                  ),
                  for (final (i, e) in matches.indexed)
                    ListTile(
                      leading: const Icon(Icons.link),
                      title: Text(e.description),
                      subtitle: Text(
                        '${formatDate(e.date)} · ${formatMad(e.amountMad)}',
                      ),
                      onTap: () => Navigator.pop(dialog, i),
                    ),
                  Text(
                    context.tr(
                      'Une dépense sera ajoutée à la date du jour. Aucun débit réel.',
                    ),
                  ),
                ],
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(context.tr('Annuler')),
          ),
          FilledButton(
            onPressed: () {
              if (ModalRoute.of(dialog)?.isCurrent == true) {
                Navigator.pop(dialog, -1);
              }
            },
            child: Text(
              context.tr(
                matches.isEmpty ? 'Enregistrer' : 'Ajouter une autre dépense',
              ),
            ),
          ),
        ],
      ),
    );
    if (context.mounted && choice != null) {
      if (choice >= 0) {
        await _run(
          context,
          () => provider.link(due, matches[choice]),
          success: 'Paiement lié',
        );
        return;
      }
      await _run(
        context,
        () => provider.record(due),
        success: 'Dépense enregistrée',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RecurringProvider>();
    final list = provider.upcoming;
    final today = provider.today;
    final theme = Theme.of(context);
    final remaining = provider.outstanding;
    final add = context.tr('Ajouter une échéance');
    return Scaffold(
      appBar: brandBar(context, context.tr('Dépenses récurrentes')),
      body: SafeArea(
        child: provider.failed
            ? EmptyState(
                icon: Icons.error_outline,
                message: context.tr(
                  'Impossible de terminer cette action. Réessayez.',
                ),
                actionLabel: context.tr('Réessayer'),
                onAction: provider.load,
              )
            : !provider.ready || !provider.expenses.loaded
            ? Center(child: Text(context.tr('Chargement…')))
            : AbsorbPointer(
                absorbing: provider.busy,
                child: ListView(
                  padding: pageInsets(context),
                  children: [
                    if (provider.busy) const LinearProgressIndicator(),
                    if (list.isEmpty)
                      EmptyState(
                        icon: Icons.event_repeat_rounded,
                        message: context.tr(
                          'Planifiez le loyer, les factures et les abonnements mensuels.',
                        ),
                        actionLabel: add,
                        onAction: () => _edit(context, provider),
                      )
                    else ...[
                      Card(
                        color: theme.colorScheme.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.tr(
                                  'Prochaines échéances avant la fin du mois',
                                ),
                                style: TextStyle(
                                  color: theme.colorScheme.onPrimaryContainer,
                                ),
                              ),
                              Text(
                                formatMad(remaining),
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  color: theme.colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => _edit(context, provider),
                        label: Text(add),
                        icon: const Icon(Icons.add),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      context.tr(
                        'Confirmez un paiement pour ajouter une dépense ou lier une dépense du même mois et du même montant.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (provider.android)
                      Card(
                        child: SwitchListTile.adaptive(
                          value: provider.notifications,
                          title: Text(context.tr('Rappels de paiement')),
                          subtitle: Text(
                            context.tr(
                              provider.notificationError
                                  ? 'Autorisez les notifications dans les réglages Android.'
                                  : 'Trois jours avant et le jour prévu, sans nom ni montant.',
                            ),
                          ),
                          onChanged: (value) => _run(
                            context,
                            () => provider.enable(value),
                            error: 'Autorisez les notifications dans les réglages Android.',
                          ),
                        ),
                      ),
                    if (provider.android) const SizedBox(height: 12),
                    for (final due in list)
                      Card(
                        key: ValueKey(due.id),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      due.bill.name,
                                      style: theme.textTheme.titleLarge,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: context.tr('Modifier'),
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () =>
                                        _edit(context, provider, due.bill),
                                  ),
                                  ConfirmAction(
                                    compact: true,
                                    label: context.tr('Supprimer'),
                                    question: context.tr(
                                      'Arrêter cette série ?',
                                    ),
                                    detail: context.tr(
                                      'Les dépenses déjà enregistrées seront conservées.',
                                    ),
                                    action: context.tr('Supprimer'),
                                    onConfirm: () => provider.remove(due.bill),
                                  ),
                                ],
                              ),
                              Text(
                                '${formatMad(due.bill.amount)} · ${context.tr(due.bill.category)}',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _when(context, due, today),
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: due.date.isBefore(today)
                                      ? theme.colorScheme.error
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: () =>
                                    _record(context, provider, due),
                                icon: const Icon(Icons.check),
                                label: Text(context.tr('Paiement effectué')),
                              ),
                              TextButton(
                                onPressed: () async {
                                  final yes = await showDialog<bool>(
                                    context: context,
                                    builder: (dialog) => AlertDialog(
                                      scrollable: true,
                                      title: Text(
                                        context.tr('Ignorer cette échéance ?'),
                                      ),
                                      content: Text(
                                        '${due.bill.name} · ${formatDate(due.date)}\n${context.tr("La série continuera le mois suivant.")}',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(dialog),
                                          child: Text(context.tr('Annuler')),
                                        ),
                                        FilledButton(
                                          onPressed: () =>
                                              Navigator.pop(dialog, true),
                                          child: Text(
                                            context.tr(
                                              'Ignorer cette échéance',
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (yes == true && context.mounted) {
                                    await _run(
                                      context,
                                      () => provider.skip(due),
                                    );
                                  }
                                },
                                child: Text(
                                  context.tr('Ignorer cette échéance'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Editor extends StatefulWidget {
  const _Editor(this.bill, this.today);
  final MonthlyBill? bill;
  final DateTime today;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  final form = GlobalKey<FormState>();
  late String name = widget.bill?.name ?? '';
  late String amount = widget.bill?.amount.toStringAsFixed(2) ?? '';
  late String category = widget.bill?.category ?? 'Logement';
  late DateTime first = widget.bill?.first ?? widget.today;
  @override
  Widget build(BuildContext context) {
    final today = widget.today;
    return AlertDialog(
      scrollable: true,
      title: Text(
        context.tr(
          widget.bill == null ? 'Ajouter une échéance' : 'Modifier la série',
        ),
      ),
      content: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              initialValue: name,
              decoration: InputDecoration(labelText: context.tr('Nom')),
              maxLength: 100,
              validator: (s) =>
                  name.isEmpty ? context.tr('Indiquez un nom') : null,
              onChanged: (s) => name = s.trim(),
            ),
            TextFormField(
              initialValue: amount,
              textDirection: TextDirection.ltr,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: context.tr('Montant'),
                suffixText: 'MAD',
                errorMaxLines: 4,
              ),
              onChanged: (s) =>
                  amount = normalizeDigits(s.trim())
                      .replaceAll(RegExp('[,٫]'), '.'),
              validator: (_) => !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(amount)
                  ? context.tr('Veuillez saisir un montant valide')
                  : context.validation(Validators.validateAmount(amount)),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: category,
              isExpanded: true,
              decoration: InputDecoration(labelText: context.tr('Catégorie')),
              items: [
                for (final c in AppCategory.names)
                  DropdownMenuItem(value: c, child: Text(context.tr(c))),
              ],
              onChanged: (v) => category = v!,
            ),
            const SizedBox(height: 16),
            Text(context.tr('Première échéance')),
            OutlinedButton.icon(
              onPressed: () async {
                final min = DateTime(today.year, today.month);
                final d = await showDatePicker(
                  context: context,
                  initialDate: first.isBefore(min) ? today : first,
                  firstDate: min,
                  lastDate: DateTime(today.year + 10, 12, 31),
                );
                if (mounted && d != null) setState(() => first = d);
              },
              icon: const Icon(Icons.event_outlined),
              label: Text(formatDate(first)),
            ),
            Text(
              context.tr(
                'Chaque mois à cette date, ou le dernier jour des mois plus courts.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr('Annuler')),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate() &&
                ModalRoute.of(context)?.isCurrent == true) {
              Navigator.pop(
                context,
                MonthlyBill(
                  widget.bill?.id ??
                      DateTime.now().microsecondsSinceEpoch.toString(),
                  name,
                  double.parse(amount),
                  category,
                  first,
                  skipped: widget.bill?.skipped ?? const {},
                ),
              );
            }
          },
          child: Text(context.tr('Enregistrer')),
        ),
      ],
    );
  }
}
