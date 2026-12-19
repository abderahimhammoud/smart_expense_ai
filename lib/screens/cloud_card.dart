import '../language.dart';
import 'login_screen.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/cloud_session.dart';
import '../providers/auth_provider.dart';

Future<bool?> _logoutChoice(BuildContext context, bool premium) =>
    showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(context.tr('Déconnexion du compte')),
        content: Text(
          premium
              ? context.tr(
                  'Si vous supprimez la copie, les modifications non synchronisées seront perdues. La sauvegarde distante sera conservée.',
                )
              : context.tr(
                  'Si vous supprimez la copie, toutes les données locales de ce compte seront perdues.',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(context.tr('Annuler')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(context.tr('Conserver')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(context.tr('Supprimer la copie')),
          ),
        ],
      ),
    );

String _plan(BuildContext context, CloudSession session) {
  if (!session.cached) return context.tr('Gratuit · Profil local');
  if (!session.signedIn) return context.tr('Statut à vérifier');
  return session.premium ? 'Premium' : context.tr('Gratuit');
}

class CloudCard extends StatelessWidget {
  const CloudCard({super.key});
  @override
  Widget build(BuildContext context) {
    final session = context.watch<CloudSession>();
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.person_outline)),
        title: Text(context.tr('Mon profil')),
        subtitle: Text(_plan(context, session)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
        ),
      ),
    );
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final session = context.watch<CloudSession>();
    final auth = context.watch<AuthProvider>();
    final text = Theme.of(context).textTheme;
    final guest = auth.userId == 'local';
    final paid = session.premium;
    final name = guest ? context.tr('Invité') : auth.name?.trim() ?? '';
    final email = auth.email?.trim() ?? '';
    final label = name.isNotEmpty
        ? name
        : auth.username ?? context.tr('Mon compte');
    Widget feature(IconData icon, String name, {bool locked = false}) =>
        ListTile(
          leading: Icon(icon),
          title: Text(name),
          trailing: Icon(
            locked ? Icons.lock_outline : Icons.check_circle_outline,
            semanticLabel: locked
                ? context.tr('Réservé à Premium')
                : context.tr('Inclus'),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Mon profil'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Card(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: const Color(0xff202020),
                          child: Icon(
                            guest ? Icons.person_outline : Icons.person,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: text.titleLarge?.copyWith(
                            color: const Color(0xff202020),
                          ),
                        ),
                        if (email.isNotEmpty && email != label)
                          Text(
                            email,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.black87),
                          ),
                        const SizedBox(height: 8),
                        Chip(
                          avatar: Icon(
                            paid
                                ? Icons.workspace_premium_outlined
                                : Icons.account_circle_outlined,
                          ),
                          label: Text(_plan(context, session)),
                        ),
                        Text(
                          session.signedIn
                              ? context.tr('Connecté')
                              : session.cached
                              ? context.tr('Session à renouveler')
                              : guest
                              ? context.tr('Sans compte')
                              : context.tr('Profil sur cet appareil'),
                          style: const TextStyle(color: Colors.black87),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(context.tr('Mes fonctionnalités'), style: text.titleLarge),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      feature(
                        Icons.receipt_long_outlined,
                        context.tr('Dépenses, statistiques et budgets'),
                      ),
                      feature(
                        Icons.chat_bubble_outline,
                        context.tr('Coach hors ligne'),
                      ),
                      const Divider(),
                      feature(
                        Icons.cloud_sync_outlined,
                        context.tr('Synchronisation entre appareils'),
                        locked: !paid,
                      ),
                      feature(
                        Icons.restore,
                        context.tr('Sauvegarde et restauration'),
                        locked: !paid,
                      ),
                      feature(
                        Icons.auto_awesome_outlined,
                        context.tr('Coach en ligne'),
                        locked: !paid,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  session.cached
                      ? session.status
                      : context.tr('Vos données restent sur cet appareil.'),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                if (!session.signedIn)
                  FilledButton(
                    onPressed: session.busy
                        ? null
                        : () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  const LoginScreen(fromProfile: true),
                            ),
                          ),
                    child: Text(
                      session.cached
                          ? context.tr('Se reconnecter')
                          : context.tr('Se connecter à un compte'),
                    ),
                  )
                else ...[
                  if (!paid)
                    FilledButton.icon(
                      onPressed: session.busy
                          ? null
                          : () => _checkout(context, session, label),
                      icon: const Icon(Icons.workspace_premium_outlined),
                      label: Text(context.tr('Passer à Premium')),
                    ),
                  if (session.needsConsent) ...[
                    Text(
                      context.tr(
                        'Votre compte est Premium. Activez la synchronisation pour envoyer vos dépenses, budgets et règles au serveur.',
                      ),
                    ),
                    FilledButton(
                      onPressed: session.busy ? null : session.allowSync,
                      child: Text(context.tr('Activer la synchronisation')),
                    ),
                  ] else if (paid)
                    FilledButton(
                      onPressed: session.busy ? null : session.sync,
                      child: Text(context.tr('Synchroniser et restaurer')),
                    ),
                  TextButton.icon(
                    onPressed: session.busy ? null : session.sync,
                    icon: const Icon(Icons.refresh),
                    label: Text(context.tr('Actualiser le statut')),
                  ),
                ],
                if (session.cached)
                  TextButton(
                    onPressed: () async {
                      final erase = await _logoutChoice(context, paid);
                      if (erase == null || !context.mounted) return;
                      final nav = Navigator.of(context);
                      try {
                        await session.disconnect(erase);
                        if (nav.mounted) nav.popUntil((r) => r.isFirst);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                context.tr(
                                  'Déconnexion impossible. Réessayez.',
                                ),
                              ),
                            ),
                          );
                        }
                      }
                    },
                    child: Text(context.tr('Se déconnecter')),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _checkout(
  BuildContext context,
  CloudSession session,
  String email,
) async {
  final owner = context.read<AuthProvider>().userId;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: Text(context.tr('Passer à Premium')),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(email),
          const SizedBox(height: 16),
          Text(
            context.tr(
              'Synchronisation, sauvegarde, restauration et coach en ligne.',
            ),
          ),
          const SizedBox(height: 16),
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.credit_card, color: Colors.black87),
                  const SizedBox(height: 12),
                  Text(
                    context.tr('Carte fictive •••• 4242'),
                    style: const TextStyle(color: Colors.black87),
                  ),
                  const Text(
                    '29 MAD',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            context.tr(
              'Simulation uniquement. Aucun débit réel. Une confirmation active Premium sur ce compte.',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: Text(context.tr('Annuler')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(context.tr('Simuler le paiement')),
        ),
      ],
    ),
  );
  if (confirmed != true ||
      !context.mounted ||
      context.read<AuthProvider>().userId != owner) {
    return;
  }
  String message;
  try {
    await session.simulatePayment();
    message = 'Premium activé. Aucun débit réel.';
  } on StateError catch (error) {
    message = error.message;
  } catch (_) {
    message =
        'Paiement non confirmé. Vérifiez le serveur puis actualisez le statut.';
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
