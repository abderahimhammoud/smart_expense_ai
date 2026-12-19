import '../widgets/settings_action.dart';
import '../theme/app_motion.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/widgets/brand.dart';

import 'capture_provider.dart';
import 'capture_inbox_screen.dart';
import 'learn_mode_screen.dart';

class WalletCaptureScreen extends StatefulWidget {
  const WalletCaptureScreen({super.key});
  @override
  State<WalletCaptureScreen> createState() => _WalletCaptureScreenState();
}

class _WalletCaptureScreenState extends State<WalletCaptureScreen> {
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    final p = context.read<CaptureProvider>();
    p.sync();
    timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        p.sync();
      }
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Future<bool> confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        animationStyle: AppMotion.overlay(context),
        builder: (ctx) => AlertDialog(
          title: Text(title),
          scrollable: true,
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> edit(CaptureProvider p, [String? currency]) async {
    final form = GlobalKey<FormState>();
    var input = '';
    final result = await showDialog<String>(
      context: context,
      animationStyle: AppMotion.overlay(context),
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(
          currency == null
              ? 'Ajouter une application'
              : 'Taux indicatif · 1 $currency en MAD',
        ),
        content: Form(
          key: form,
          child: TextFormField(
            autofocus: true,
            initialValue: p.rates[currency]?.toString(),
            decoration: InputDecoration(
              hintText: currency == null ? 'com.exemple.wallet' : 'MAD',
            ),
            keyboardType: currency == null
                ? TextInputType.text
                : const TextInputType.numberWithOptions(decimal: true),
            validator: (v) {
              input = (v ?? '').trim();
              if (currency == null) {
                return RegExp(r'^[a-zA-Z]\w*(?:\.[a-zA-Z]\w*)+$')
                            .hasMatch(input) &&
                        input != 'com.android.shell'
                    ? null
                    : 'Nom de package invalide';
              }
              input = input.replaceAll(',', '.');
              final n = double.tryParse(input);
              return n != null && n.isFinite && n > 0 && n <= 1000
                  ? null
                  : 'Taux invalide';
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(ctx, input);
              }
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    if (result == null) return;
    if (currency == null) {
      await p.configure(package: result);
    } else {
      await p.configure(currency: currency, rate: double.parse(result));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<CaptureProvider>();
    void open(Widget page) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    return Scaffold(
      appBar: brandBar(context, 'Capture des paiements Wallet'),
      body: ListView(
        padding: pageInsets(context),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    p.active && p.connected
                        ? Icons.check_circle_outline
                        : Icons.notifications_off_outlined,
                  ),
                  title: Text(
                    p.granted ? 'Accès accordé' : 'Accès non accordé',
                  ),
                  subtitle: Text(
                    'Service : ${p.active ? (p.connected ? "actif" : "déconnecté") : "inactif"} · En attente : ${p.queued}',
                  ),
                ),
                if (p.failed)
                  const Text('Synchronisation impossible. Réessayez.'),
                if (!p.granted)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        FilledButton(
                          onPressed: () async {
                            if (await confirm(
                              'Accès aux notifications',
                              'Android accorde un accès étendu. En capture normale, seules les applications autorisées sont lues. Le mode apprentissage est séparé et temporaire. La file locale conserve les messages jusqu’à la synchronisation, sept jours maximum. Ensuite seuls les champs extraits restent. Aucun envoi réseau.',
                              'Continuer',
                            )) {
                              try {
                                await p.service.openAccessSettings();
                              } catch (_) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Ouvrez les paramètres de notifications Android.',
                                      ),
                                    ),
                                  );
                                }
                              }
                            }
                          },
                          child: const Text(
                            "Autoriser l'accès aux notifications",
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          style: TextStyle(fontSize: 13, height: 1.45),
                          'Android 13 et versions ultérieures : pour une installation hors magasin, « Autoriser les paramètres restreints » peut être nécessaire dans les informations de l’application. Vérifiez sa provenance.',
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Activer la capture'),
                  value: p.enabled,
                  onChanged: p.granted ? (v) => p.configure(enable: v) : null,
                ),
                SwitchListTile(
                  title: const Text('Mettre en pause'),
                  value: p.paused,
                  onChanged: p.enabled ? (v) => p.configure(pause: v) : null,
                ),
                SwitchListTile(
                  title: const Text('Ajouter automatiquement'),
                  subtitle: const Text('Uniquement les paiements en MAD.'),
                  value: p.autoAddEnabled,
                  onChanged: (v) => p.configure(auto: v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.inbox_outlined),
              title: const Text('Paiements capturés'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => open(const CaptureInboxScreen()),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              await p.sync();
              if (context.mounted && !p.failed) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Synchronisation terminée.')),
                );
              }
            },
            icon: const Icon(Icons.sync),
            label: const Text('Synchroniser maintenant'),
          ),
          const SizedBox(height: 16),
          Text(
            'Applications autorisées',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          for (final pkg in p.packages)
            CheckboxListTile(
              value: p.allowlist.contains(pkg),
              title: Text(defaultWallets[pkg] ?? pkg),
              subtitle: defaultWallets.containsKey(pkg) ? Text(pkg) : null,
              onChanged: (v) => p.configure(package: pkg, allow: v == true),
            ),
          TextButton(
            onPressed: () => edit(p),
            child: const Text('Ajouter par nom de package'),
          ),
          OutlinedButton(
            onPressed: p.active && p.connected
                ? () => open(const LearnModeScreen())
                : null,
            child: const Text('Mode apprentissage (5 min)'),
          ),
          const SizedBox(height: 16),
          Text(
            'Taux indicatifs',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          for (final rate in p.rates.entries)
            ListTile(
              title: Text('1 ${rate.key} ≈ ${rate.value} MAD'),
              subtitle: const Text('Taux indicatif · à vérifier'),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => edit(p, rate.key),
            ),
          const Text(
            'Si les notifications arrivent en retard, vérifiez l’optimisation de la batterie pour FinFloussi.',
          ),
          ConfirmAction(
            label: 'Supprimer les données capturées',
            question: 'Supprimer les données capturées ?',
            detail: 'La file, l’apprentissage et l’historique seront effacés. Les dépenses déjà créées seront conservées.',
            action: 'Supprimer',
            onConfirm: p.clearAll,
          ),
        ],
      ),
    );
  }
}
