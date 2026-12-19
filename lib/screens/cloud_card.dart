import '../language.dart';
import 'login_screen.dart';
import 'profile_editor.dart';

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
  if (!session.cached && session.premium) return context.tr('Premium · Démo');
  if (!session.cached) return context.tr('Gratuit · Profil local');
  if (!session.signedIn) return context.tr('Statut à vérifier');
  return session.premium ? 'Premium' : context.tr('Gratuit');
}

class CloudCard extends StatelessWidget {
  const CloudCard({super.key});
  @override
  Widget build(BuildContext context) {
    final session = context.watch<CloudSession>();
    final auth = context.watch<AuthProvider>();
    final name = auth.userId == 'local' && auth.firstName.isEmpty
        ? context.tr('Invité')
        : auth.name?.trim() ?? '';
    final email = auth.email?.trim() ?? '';
    final initials = name.contains('@')
        ? ''
        : name
              .split(RegExp(r'\s+'))
              .where((s) => s.isNotEmpty)
              .take(2)
              .map((s) => s.characters.first)
              .join()
              .toUpperCase();
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: auth.avatar == null && initials.isNotEmpty
            ? CircleAvatar(
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.onPrimaryContainer,
                child: FittedBox(
                  child: Text(
                    initials,
                    style: TextStyle(color: colors.onPrimaryContainer),
                  ),
                ),
              )
            : ProfileAvatar(auth.avatar),
        title: Text(context.tr('Mon profil')),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (name.isNotEmpty) Text(name),
            if (email.isNotEmpty && email != name) Text(email),
            Text(_plan(context, session)),
          ],
        ),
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
    final guest = auth.userId == 'local' || auth.userId == null;
    final colors = Theme.of(context).colorScheme;
    final paid = session.premium;
    final online = session.signedIn && paid;
    final name = guest && auth.firstName.isEmpty
        ? context.tr('Invité')
        : auth.name?.trim() ?? '';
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
                        ProfileAvatar(auth.avatar, radius: 36),
                        const SizedBox(height: 12),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: text.titleLarge?.copyWith(
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                        if (email.isNotEmpty && email != label)
                          Text(
                            email,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: colors.onPrimaryContainer),
                          ),
                        if (auth.age != null)
                          Text(
                            '${context.tr("Âge")} · ${auth.age}',
                            style: TextStyle(color: colors.onPrimaryContainer),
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
                              : context.tr('Connecté'),
                          style: TextStyle(color: colors.onPrimaryContainer),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: colors.onPrimaryContainer,
                          ),
                          icon: const Icon(Icons.edit_outlined),
                          label: Text(context.tr('Modifier le profil')),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => const ProfileEditor(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (!paid && (!session.cached || session.signedIn)) ...[
                  const SizedBox(height: 12),
                  Text(
                    context.tr(
                      session.signedIn
                          ? 'Testez Premium sur ce compte pour 29 MAD simulés. Aucun débit réel.'
                          : 'La démo à 29 MAD change le statut de ce profil uniquement. Aucun débit réel.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: session.busy
                        ? null
                        : () => _checkout(context, session),
                    icon: const Icon(Icons.workspace_premium_outlined),
                    label: Text(context.tr('Passer à Premium')),
                  ),
                ],
                if (paid && !online)
                  Text(
                    context.tr(
                      'Les services en ligne nécessitent un compte Premium connecté.',
                    ),
                    textAlign: TextAlign.center,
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
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Text(
                          context.tr('Avec un compte Premium connecté'),
                          style: text.titleMedium,
                        ),
                      ),
                      feature(
                        Icons.cloud_sync_outlined,
                        context.tr('Synchronisation entre appareils'),
                        locked: !online,
                      ),
                      feature(
                        Icons.restore,
                        context.tr('Sauvegarde et restauration'),
                        locked: !online,
                      ),
                      feature(
                        Icons.auto_awesome_outlined,
                        context.tr('Coach en ligne'),
                        locked: !online,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  session.cached
                      ? context.tr(session.status)
                      : context.tr('Vos données restent sur cet appareil.'),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                if (!session.signedIn && (guest || session.cached))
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
                else if (session.signedIn) ...[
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

Future<void> _checkout(BuildContext context, CloudSession session) async {
  final owner = context.read<AuthProvider>().userId;
  const demoCode = '424242';
  final codeField = GlobalKey<FormFieldState<String>>();
  void confirm(BuildContext dialog) {
    if (codeField.currentState!.validate()) Navigator.pop(dialog, true);
  }

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: Text(context.tr('Passer à Premium')),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.tr(
              session.signedIn
                  ? 'Synchronisation, sauvegarde, restauration et coach en ligne.'
                  : 'Démo sur cet appareil uniquement. Les services en ligne restent verrouillés.',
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
          Text(context.tr('Simulation uniquement. Aucun débit réel.')),
          const SizedBox(height: 16),
          TextFormField(
            key: codeField,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: context.tr('Code de paiement'),
              helperText: '${context.tr("Code de démo")} · $demoCode',
            ),
            validator: (value) => value?.trim() == demoCode
                ? null
                : '${context.tr("Code incorrect. Saisissez")} $demoCode',
            onFieldSubmitted: (_) => confirm(dialog),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: Text(context.tr('Annuler')),
        ),
        FilledButton(
          onPressed: () => confirm(dialog),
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
  if (context.mounted && context.read<AuthProvider>().userId == owner) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.tr(message))));
  }
}
