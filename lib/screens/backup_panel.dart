import 'package:flutter/foundation.dart';

import '../providers/expense_provider.dart';
import 'backup_actions.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../language.dart';
import '../services/cloud_session.dart';

class BackupPanel extends StatelessWidget {
  const BackupPanel({super.key, this.expanded = false});
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<CloudSession>();
    final online = session.signedIn && session.premium;
    final enabled = online && !session.needsConsent;
    final last = session.cached ? session.lastSync : null;
    final locale = MaterialLocalizations.of(context);
    final style = Theme.of(context).textTheme;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: Icon(
              enabled ? Icons.cloud_sync_outlined : Icons.cloud_off_outlined,
            ),
            title: Text(
              context.tr(
                enabled
                    ? 'Synchronisation activée'
                    : 'Synchronisation désactivée',
              ),
            ),
            subtitle: session.cached ? Text(context.tr(session.status)) : null,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (last != null)
                  Text(
                    fillMessage(
                      context.tr(
                        'Dernière synchronisation réussie sur cet appareil · {0}',
                      ),
                      [
                        '${locale.formatMediumDate(last)} · ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(last), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}',
                      ],
                    ),
                    style: style.bodySmall,
                  )
                else if (online)
                  Text(
                    context.tr(
                      'Aucune synchronisation confirmée sur cet appareil.',
                    ),
                    style: style.bodySmall,
                  ),
                const SizedBox(height: 8),
                if (!session.cached || (session.signedIn && !online))
                  Text(
                    context.tr(
                      'Sans sauvegarde en ligne, la perte de cet appareil ou la suppression de l’application peut effacer vos données.',
                    ),
                  ),
                if (expanded && !online) const SizedBox(height: 8),
                if (online || expanded)
                  Text(
                    context.tr(
                      'La synchronisation envoie vos dépenses, budgets mensuels et règles au serveur et les fusionne avec les données du compte.',
                    ),
                  ),
                if (online) ...[
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: session.busy
                        ? null
                        : enabled
                        ? session.sync
                        : session.allowSync,
                    child: Text(
                      context.tr(
                        enabled
                            ? 'Synchroniser et restaurer'
                            : 'Activer la synchronisation',
                      ),
                    ),
                  ),
                  if (enabled)
                    TextButton(
                      onPressed: session.busy ? null : session.pauseSync,
                      child: Text(context.tr('Suspendre la synchronisation')),
                    ),
                ],
              ],
            ),
          ),
          if (expanded &&
              !kIsWeb &&
              defaultTargetPlatform == TargetPlatform.android)
            if (context.watch<ExpenseProvider?>()?.userId case final owner?)
              BackupActions(owner: owner, key: ValueKey(owner)),
          ExpansionTile(
            shape: const Border(),
            initiallyExpanded: expanded,
            title: Text(context.tr('Que puis-je restaurer ?')),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!online && !expanded)
                Text(
                  context.tr(
                    'La synchronisation envoie vos dépenses, budgets mensuels et règles au serveur et les fusionne avec les données du compte.',
                  ),
                ),
              if (!online && !expanded) const SizedBox(height: 8),
              Text(
                context.tr(
                  'Sur un autre appareil, connectez-vous au même compte Premium et activez la synchronisation. Seules les données déjà synchronisées peuvent être récupérées.',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.tr(
                  'Les plafonds par catégorie, objectifs, échéanciers, photos et préférences ne sont pas sauvegardés en ligne.',
                ),
              ),
              if (online) ...[
                const SizedBox(height: 8),
                Text(
                  context.tr(
                    'La pause conserve la copie en ligne. Le Coach, la voix et le scanner en ligne peuvent toujours envoyer des données si vous les utilisez.',
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
