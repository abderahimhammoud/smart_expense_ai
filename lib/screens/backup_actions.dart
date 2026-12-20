import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../coach/settings.dart';
import '../language.dart';
import '../providers/recurring_provider.dart';
import '../services/cloud_session.dart';
import '../services/ledger_backup.dart';

class BackupActions extends StatefulWidget {
  const BackupActions({super.key, required this.owner});
  final String owner;
  @override
  State<BackupActions> createState() => _BackupActionsState();
}

class _BackupActionsState extends State<BackupActions> {
  static const channel = MethodChannel('finfloussi/backup');
  bool busy = false;
  Future<void> _run(bool restore) async {
    if (busy) return;
    final session = context.read<CloudSession>();
    final bills = context.read<RecurringProvider?>();
    final coach = context.read<CoachSettingsProvider?>();
    final owner = widget.owner;
    String? active() =>
        mounted &&
            session.auth.userId == owner &&
            session.expenses.userId == owner &&
            !session.busy
        ? owner
        : null;
    void message(String text) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(context.tr(text))));
      }
    }

    setState(() => busy = true);
    var committed = false;
    try {
      await Future.wait([
        session.expenses.saved,
        session.budgets.saved,
        session.rules.saved,
        if (bills != null) bills.saved,
        if (coach != null) coach.saved,
      ]);
      final db = await session.store.store.database;
      if (active() == null || (bills != null && (!bills.ready || bills.busy))) {
        throw StateError('Profil indisponible');
      }
      if (!restore) {
        final file = await (await LedgerBackup.capture(db, owner)).encode();
        if (active() == null) return;
        if (await channel.invokeMethod<bool>('save', file) == true) {
          message('Sauvegarde enregistrée.');
        }
        return;
      }
      final file = await channel.invokeMethod<String>('open');
      if (file == null || active() != 'local') return;
      final archive = await LedgerBackup.decode(file);
      if (!mounted || active() != 'local') return;
      final confirm = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(context.tr('Restaurer dans le profil invité ?')),
          content: Text(
            fillMessage(
              context.tr(
                '{0} dépenses, {1} budgets, {2} règles, {3} plafonds, {4} objectifs. Échéanciers et charges inclus si présents. Les rappels resteront désactivés.',
              ),
              [
                for (final table in [
                  'expenses',
                  'budgets',
                  'category_rules',
                  'category_limits',
                  'savings_goals',
                ])
                  archive.count(table),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(context.tr('Annuler')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(context.tr('Restaurer le fichier')),
            ),
          ],
        ),
      );
      if (confirm != true || active() != 'local') return;
      await archive.restore(db, active);
      committed = true;
      if (active() != 'local') return;
      await Future.wait([
        session.expenses.loadForUser(owner),
        session.budgets.loadForUser(owner),
        session.rules.loadForUser(owner),
        if (bills != null) bills.load(),
        if (coach != null) coach.load(),
      ]);
      if (bills?.failed == true) throw StateError('Rechargement');
      message('Données restaurées.');
    } on OccupiedProfile {
      message(
        'Le profil invité contient déjà des données. Rien n’a été remplacé.',
      );
    } catch (_) {
      message(
        committed
            ? 'Restauration terminée. Rouvrez l’application pour actualiser les données.'
            : restore
            ? 'Restauration impossible. Vérifiez le fichier et le profil invité.'
            : 'Sauvegarde impossible. Vérifiez le profil, la taille et l’espace disponible.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final blocked = busy || context.watch<CloudSession>().busy;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('Sauvegarde par fichier'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            context.tr(
              'Fichier non chiffré (8 Mo max.). Gardez une copie privée hors du téléphone. Données financières incluses, hors photos, historique Wallet et compte. Restauration dans un profil invité vide uniquement.',
            ),
          ),
          OutlinedButton.icon(
            onPressed: blocked ? null : () => _run(false),
            icon: const Icon(Icons.file_download_outlined),
            label: Text(context.tr('Enregistrer une sauvegarde')),
          ),
          if (widget.owner == 'local')
            OutlinedButton.icon(
              onPressed: blocked ? null : () => _run(true),
              icon: const Icon(Icons.restore),
              label: Text(context.tr('Restaurer le fichier')),
            ),
          if (busy) const LinearProgressIndicator(),
        ],
      ),
    );
  }
}
