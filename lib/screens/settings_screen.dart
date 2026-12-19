import '../language.dart';
import 'cloud_card.dart';
import '../services/cloud_session.dart';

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

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String query = '';
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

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
    final cloud = context.watch<CloudSession?>();

    final language = context.watch<AppLanguage?>();
    final rules = context.watch<RulesProvider?>();
    final appearance = context.watch<ThemeProvider?>();
    final coachSettings = context.watch<CoachSettingsProvider?>();
    bool matches(List<String> labels) =>
        query.isEmpty ||
        labels.any((label) => label.toLowerCase().contains(query));
    final account = matches([
      context.tr('Compte'),
      context.tr('Mon profil'),
      context.tr('Se déconnecter'),
    ]);
    final preferences = matches([
      context.tr('Préférences'),
      context.tr('Langue de l’application'),
      context.tr('Apparence'),
      context.tr('Clair'),
      context.tr('Sombre'),
      context.tr('Système'),
      ...AppLanguage.names.values,
    ]);
    final finance = matches([
      context.tr('Gestion financière'),
      context.tr('Budget mensuel'),
      context.tr('Règles personnelles'),
    ]);
    final personal = <Widget>[
      if (account) ...[
        if (cloud != null) const CloudCard(),
        if (auth != null &&
            auth.isAuthenticated &&
            auth.userId != 'local' &&
            cloud?.cached != true)
          _Account(auth: auth),
      ],
      if (preferences && (language != null || appearance != null)) ...[
        title(context.tr('Préférences')),
        if (language != null)
          Card(
            child: SettingsAction(
              icon: Icons.language_rounded,
              title: context.tr('Langue de l’application'),
              detail: AppLanguage.names[language.locale.languageCode]!,
              onTap: () async {
                FocusScope.of(context).unfocus();
                final code = await showModalBottomSheet<String>(
                  context: context,
                  useSafeArea: true,
                  showDragHandle: true,
                  builder: (ctx) => SafeArea(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(
                            title: Text(
                              context.tr('Langue de l’application'),
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          for (final item in AppLanguage.names.entries)
                            ListTile(
                              title: Text(item.value),
                              selected:
                                  language.locale.languageCode == item.key,
                              trailing: language.locale.languageCode == item.key
                                  ? const Icon(Icons.check_circle)
                                  : null,
                              onTap: () => Navigator.pop(ctx, item.key),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
                if (code == null || !context.mounted) return;
                search.clear();
                setState(() => query = '');
                final saved = await language.select(code);
                if (!saved && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        context.tr('Impossible d’enregistrer la langue.'),
                      ),
                    ),
                  );
                }
              },
            ),
          ),
        if (appearance != null) const ThemeModeTile(),
      ],
      if (finance) ...[
        title(context.tr('Gestion financière')),
        const SettingsBudgetCard(),
        if (rules != null) const SettingsRulesCard(),
      ],
    ];
    final tools = <Widget>[
      if (coach != null &&
          matches([
            context.tr('Assistant intelligent'),
            context.tr('Coach budgétaire'),
            context.tr('Charges et préférences'),
          ])) ...[
        title(context.tr('Assistant intelligent')),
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
                      context.tr('Coach budgétaire'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: kSpace8),
                Text(
                  coach.online
                      ? context.tr('En ligne pour cette session')
                      : context.tr('Mode hors ligne'),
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
                  child: Text(context.tr('Ouvrir le Coach')),
                ),
                if (coachSettings != null)
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: AppColors.ink),
                    onPressed: () => open(const CoachSettingsScreen()),
                    child: Text(
                      context.tr('Charges et préférences'),
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
      if (matches([
        context.tr('Scanner et Wallet'),
        context.tr('Photo en dépense'),
        context.tr('Capture des paiements Wallet'),
      ])) ...[
        if (photos || hasWallet) title(context.tr('Scanner et Wallet')),
        if (photos) const PhotoSettings(),
        if (hasWallet)
          Card(
            child: SettingsAction(
              icon: Icons.wallet_outlined,
              title: context.tr('Capture des paiements Wallet'),
              tint: categoryBackgroundColor('Loisirs'),
              detail: wallet.failed
                  ? context.tr('Synchronisation impossible')
                  : !wallet.granted
                  ? context.tr('Accès aux notifications non accordé')
                  : !wallet.enabled
                  ? context.tr('Accès accordé · Capture désactivée')
                  : wallet.paused
                  ? context.tr('Capture en pause')
                  : !wallet.connected
                  ? context.tr('Accès accordé · Service déconnecté')
                  : context.tr('Accès accordé · Capture active'),
              onTap: () => open(const WalletCaptureScreen()),
            ),
          ),
      ],
      if (matches([
        context.tr('Données et sécurité'),
        context.tr('Données locales'),
        context.tr('Alertes du Coach'),
        context.tr('Sur cet appareil'),
      ])) ...[
        Card(
          child: ExpansionTile(
            key: ValueKey(query.isNotEmpty),
            leading: const Icon(Icons.shield_outlined),
            title: Text(context.tr('Données et sécurité')),
            initiallyExpanded: query.isNotEmpty,
            children: [
              SettingsAction(
                icon: Icons.lock_outline,
                title: context.tr('Données locales'),
                detail: context.tr(
                  'Les dépenses, budgets et règles restent disponibles hors ligne dans le profil actif.',
                ),
              ),
              if (coach != null || photos || hasWallet)
                SettingsAction(
                  icon: Icons.devices_outlined,
                  tint: AppColors.ai,
                  title: context.tr('Sur cet appareil'),
                  detail: context.tr(
                    'Les préférences et historiques des outils disponibles peuvent être partagés entre les comptes de cet appareil. Gérez-les dans chaque outil.',
                  ),
                ),
              if (coach != null)
                SettingsAction(
                  icon: Icons.notifications_none_rounded,
                  tint: categoryBackgroundColor('Transport'),
                  title: context.tr('Alertes du Coach'),
                  detail: context.tr(
                    'En cas de dépassement du budget du jour, le Coach peut afficher une alerte dans l’application une fois par jour.',
                  ),
                ),
            ],
          ),
        ),
      ],
      if (account &&
          auth != null &&
          auth.isAuthenticated &&
          cloud?.cached != true)
        ConfirmAction(
          label: context.tr('Se déconnecter'),
          icon: Icons.logout,
          question: context.tr('Déconnexion'),
          detail: context.tr(
            'Fermer votre session sur cet appareil ? Votre compte et vos dépenses seront conservés.',
          ),
          action: context.tr('Se déconnecter'),
          onConfirm: () async {
            if (auth.isLoading || !auth.isAuthenticated) return;
            final nav = Navigator.of(context);
            final messenger = ScaffoldMessenger.of(context);
            final failure = context.tr(
              'La session locale n’a pas pu être effacée. Elle pourrait se rouvrir au redémarrage.',
            );
            messenger.clearSnackBars();
            // AuthDataSync vide les données du compte et AuthGate affiche LoginScreen.
            await auth.logout();
            // Les paramètres peuvent aussi être ouverts au-dessus du Coach.
            if (!auth.isAuthenticated && nav.mounted) {
              nav.popUntil((route) => route.isFirst);
            }
            if (context.mounted &&
                messenger.mounted &&
                auth.errorMessage != null) {
              messenger.showSnackBar(SnackBar(content: Text(failure)));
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
      appBar: brandBar(context, context.tr('Paramètres')),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 16,
                    children: [
                      if (language != null)
                        TextField(
                          controller: search,
                          onChanged: (value) => setState(
                            () => query = value.trim().toLowerCase(),
                          ),
                          decoration: InputDecoration(
                            hintText: context.tr(
                              'Rechercher dans les paramètres',
                            ),
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: search.text.isEmpty
                                ? null
                                : IconButton(
                                    icon: const Icon(Icons.close),
                                    tooltip: context.tr('Effacer la recherche'),
                                    onPressed: () {
                                      search.clear();
                                      setState(() => query = '');
                                    },
                                  ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(28),
                            ),
                          ),
                        ),
                      if (personal.isEmpty && tools.isEmpty)
                        Center(child: Text(context.tr('Aucun résultat'))),
                      wide && personal.isNotEmpty && tools.isNotEmpty
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: stack(personal)),
                                const SizedBox(width: kSpace24),
                                Expanded(child: stack(tools)),
                              ],
                            )
                          : stack([...personal, ...tools]),
                    ],
                  ),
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
                        : context.tr('Mon compte'),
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
