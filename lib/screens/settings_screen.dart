import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../coach/coach_screen.dart';
import '../coach/provider.dart';
import '../coach/settings.dart';
import '../coach/settings_screen.dart';
import '../photo_expense/photo_provider.dart';
import '../photo_expense/photo_screen.dart';
import '../providers/auth_provider.dart';
import '../providers/rules_provider.dart';
import '../providers/theme_provider.dart';
import '../theme/app_theme.dart';
import '../theme/category_style.dart';
import '../wallet_capture/ai_labs_provider.dart';
import '../wallet_capture/capture_provider.dart';
import '../wallet_capture/wallet_capture_screen.dart';
import '../widgets/brand.dart';
import '../widgets/settings_action.dart';
import '../widgets/settings_budget_card.dart';
import '../widgets/settings_rules_card.dart';
import '../widgets/theme_mode_tile.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider?>();
    final labs = context.watch<AiLabsProvider?>();
    final coach = labs?.coach == true ? context.watch<CoachProvider?>() : null;
    final photos =
        labs?.photoExpense == true &&
        context.watch<PhotoExpenseProvider?>()?.enabled == true;
    final wallet = labs?.walletCapture == true
        ? context.watch<CaptureProvider?>()
        : null;
    final hasWallet = wallet != null && wallet.featureEnabled;
    final theme = Theme.of(context);
    Widget title(String name) => Semantics(
      header: true,
      child: Text(name, style: theme.textTheme.titleLarge),
    );
    void open(Widget page) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => page));
    final personal = <Widget>[
      if (auth != null && auth.isAuthenticated) _Account(auth: auth),
      title('Gestion financière'),
      const SettingsBudgetCard(),
      if (context.watch<RulesProvider?>() != null) const SettingsRulesCard(),
      if (context.watch<ThemeProvider?>() != null) const ThemeModeTile(),
    ];
    final tools = <Widget>[
      if (coach != null) ...[
        title('Assistant intelligent'),
        Card(
          color: AppColors.ai,
          child: Padding(
            padding: const EdgeInsets.all(kSpace16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: kSpace8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Icon(
                      Icons.auto_awesome_outlined,
                      color: AppColors.ink,
                    ),
                    Text(
                      'Coach budgétaire',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: kSpace8),
                Text(
                  coach.online
                      ? 'En ligne pour cette session'
                      : 'Mode hors ligne',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: kSpace12),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.ink,
                    foregroundColor: AppColors.surface,
                  ),
                  onPressed: () => open(const CoachScreen()),
                  child: const Text('Ouvrir le Coach'),
                ),
                if (context.watch<CoachSettingsProvider?>() != null)
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: AppColors.ink),
                    onPressed: () => open(const CoachSettingsScreen()),
                    child: const Text(
                      'Charges et préférences',
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
      if (photos || hasWallet) title('Scanner et Wallet'),
      if (photos) const PhotoSettings(),
      if (hasWallet)
        Card(
          child: SettingsAction(
            icon: Icons.wallet_outlined,
            title: 'Capture des paiements Wallet',
            tint: categoryBackgroundColor('Loisirs'),
            detail: wallet.failed
                ? 'Synchronisation impossible'
                : !wallet.granted
                ? 'Accès aux notifications non accordé'
                : !wallet.enabled
                ? 'Accès accordé · Capture désactivée'
                : wallet.paused
                ? 'Capture en pause'
                : !wallet.connected
                ? 'Accès accordé · Service déconnecté'
                : 'Accès accordé · Capture active',
            onTap: () => open(const WalletCaptureScreen()),
          ),
        ),
      title('Données et sécurité'),
      Card(
        child: Column(
          children: [
            const SettingsAction(
              icon: Icons.lock_outline,
              title: 'Données locales',
              detail: 'Vos dépenses, budgets et règles personnelles sont liés à votre compte sur cet appareil.',
            ),
            if (coach != null || photos || hasWallet)
              SettingsAction(
                icon: Icons.devices_outlined,
                tint: AppColors.ai,
                title: 'Sur cet appareil',
                detail: 'Les préférences et historiques des outils disponibles peuvent être partagés entre les comptes de cet appareil. Gérez-les dans chaque outil.',
              ),
            if (coach != null)
              SettingsAction(
                icon: Icons.notifications_none_rounded,
                tint: categoryBackgroundColor('Transport'),
                title: 'Alertes du Coach',
                detail: 'En cas de dépassement du budget du jour, le Coach peut afficher une alerte dans l’application une fois par jour.',
              ),
          ],
        ),
      ),
      if (auth != null && auth.isAuthenticated)
        ConfirmAction(
          label: 'Se déconnecter',
          icon: Icons.logout,
          question: 'Déconnexion',
          detail: 'Fermer votre session sur cet appareil ? Votre compte et vos dépenses seront conservés.',
          action: 'Se déconnecter',
          onConfirm: () async {
            if (auth.isLoading || !auth.isAuthenticated) return;
            final nav = Navigator.of(context);
            final messenger = ScaffoldMessenger.of(context);
            messenger.clearSnackBars();
            // AuthDataSync vide les données du compte et AuthGate affiche LoginScreen.
            await auth.logout();
            // Les paramètres peuvent aussi être ouverts au-dessus du Coach.
            if (!auth.isAuthenticated && nav.mounted) {
              nav.popUntil((route) => route.isFirst);
            }
            if (messenger.mounted && auth.errorMessage != null) {
              messenger.showSnackBar(
                const SnackBar(
                  content: Text(
                    'La session locale n’a pas pu être effacée. Elle pourrait se rouvrir au redémarrage.',
                  ),
                ),
              );
            }
          },
        ),
    ];
    Widget stack(List<Widget> list) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: kSpace12,
      children: list,
    );
    return Scaffold(
      appBar: brandBar(context, 'Paramètres'),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide =
                box.maxWidth >= MediaQuery.textScalerOf(context).scale(940);
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                kSpace16,
                kSpace8,
                kSpace16,
                kSpace32,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 1120 : 600),
                  child: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: stack(personal)),
                            const SizedBox(width: kSpace24),
                            Expanded(child: stack(tools)),
                          ],
                        )
                      : stack([...personal, ...tools]),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Account extends StatelessWidget {
  const _Account({required this.auth});
  final AuthProvider auth;
  @override
  Widget build(BuildContext context) {
    final name = auth.name?.trim() ?? '';
    final username = auth.username?.trim() ?? '';
    final email = auth.email?.trim() ?? '';
    final initials = name
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s.characters.first)
        .join()
        .toUpperCase();
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Row(
          children: [
            ExcludeSemantics(
              child: CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.lime,
                foregroundColor: AppColors.ink,
                child: initials.isEmpty
                    ? const Icon(Icons.person_outline)
                    : FittedBox(
                        child: Text(
                          initials,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: AppColors.ink,
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(width: kSpace16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name.isNotEmpty
                        ? name
                        : username.isNotEmpty
                        ? username
                        : 'Mon compte',
                    style: theme.textTheme.titleLarge,
                  ),
                  if (email.isNotEmpty)
                    Text(email, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
