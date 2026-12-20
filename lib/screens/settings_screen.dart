import '../language.dart';
import '../providers/recurring_provider.dart';
import 'recurring_screen.dart';
import '../utils/input_normalization.dart';
import '../widgets/language_picker.dart';
import 'cloud_card.dart';
import 'backup_panel.dart';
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
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 4, top: 10),
        child: Text(
          name,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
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
        labels.any((label) => normalizeSearch(label).contains(query));
    final logout = matches([
      context.tr('Se déconnecter'),
      context.tr('Déconnexion'),
    ]);
    final account =
        matches([
          context.tr('Compte'),
          context.tr('Mon profil'),
          auth?.name ?? '',
          auth?.email ?? '',
          if (cloud != null) ...[
            context.tr('Modifier le profil'),
            'Premium',
            context.tr('Synchronisation entre appareils'),

            if (!cloud.premium && (!cloud.cached || cloud.signedIn)) ...[
              context.tr('Passer à Premium'),
              context.tr('Code de paiement'),
            ],
          ],
        ]) ||
        (cloud?.cached == true && logout);
    final showLanguage =
        language != null &&
        matches([
          context.tr('Préférences'),
          context.tr('Langue de l’application'),
          ...AppLanguage.names.values,
        ]);
    final showTheme =
        appearance != null &&
        matches([
          context.tr('Préférences'),
          context.tr('Apparence'),
          context.tr('Clair'),
          context.tr('Sombre'),
          context.tr('Système'),
        ]);
    final budget = matches([
      context.tr('Gestion financière'),
      context.tr('Budget mensuel'),
      context.tr('Plafonds par catégorie'),
      context.tr('Objectifs d’épargne'),
      context.tr('Reconduction automatique'),
    ]);
    final showBills =
        context.watch<RecurringProvider?>() != null &&
        matches([
          context.tr('Gestion financière'),
          context.tr('Dépenses récurrentes'),
          context.tr('Rappels de paiement'),
          context.tr('Échéance'),
          context.tr(
            'Planifiez le loyer, les factures et les abonnements mensuels.',
          ),
        ]);
    final showRules =
        rules != null &&
        matches([
          context.tr('Gestion financière'),
          context.tr('Règles personnelles'),
        ]);
    final showPhotos =
        photos &&
        matches([
          context.tr('Scanner et Wallet'),
          context.tr('Photo en dépense'),
        ]);
    final showWallet =
        hasWallet &&
        matches([
          context.tr('Scanner et Wallet'),
          context.tr('Capture des paiements Wallet'),
        ]);
    final personal = <Widget>[
      if (account &&
          (cloud != null ||
              (auth?.isAuthenticated == true && auth?.userId != 'local'))) ...[
        title(context.tr('Compte')),
        if (cloud != null)
          const CloudCard()
        else if (auth != null && auth.isAuthenticated && auth.userId != 'local')
          _Account(auth: auth),
      ],
      if (showLanguage || showTheme) ...[
        title(context.tr('Préférences')),
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showLanguage)
                SettingsAction(
                  icon: Icons.language_rounded,
                  title: context.tr('Langue de l’application'),
                  detail: AppLanguage.names[language.locale.languageCode]!,
                  onTap: () async {
                    if (await chooseLanguage(context, language) && mounted) {
                      search.clear();
                      setState(() => query = '');
                    }
                  },
                ),
              if (showLanguage && showTheme)
                const Divider(height: 1, indent: 16, endIndent: 16),
              if (showTheme) const ThemeModeTile(),
            ],
          ),
        ),
      ],
      if (budget || showRules || showBills) ...[
        title(context.tr('Gestion financière')),
        if (showBills)
          Card(
            child: SettingsAction(
              icon: Icons.event_repeat_rounded,
              title: context.tr('Dépenses récurrentes'),
              detail: context.tr('Rappels de paiement'),
              onTap: () => open(const RecurringScreen()),
            ),
          ),
        if (budget) const SettingsBudgetCard(),
        if (showRules) const SettingsRulesCard(),
      ],
    ];
    final tools = <Widget>[
      if (coach != null &&
          matches([
            context.tr('Assistant intelligent'),
            context.tr('Coach budgétaire'),
            context.tr('Ouvrir le Coach'),
            if (coachSettings != null) ...[
              context.tr('Charges fixes'),
              context.tr('Charges et préférences'),
            ],
          ])) ...[
        title(context.tr('Assistant intelligent')),
        Card(
          child: Column(
            children: [
              SettingsAction(
                icon: Icons.auto_awesome_outlined,
                tint: AppColors.ai,
                title: context.tr('Ouvrir le Coach'),
                detail: coach.online
                    ? context.tr('En ligne pour cette session')
                    : context.tr('Mode hors ligne'),
                onTap: () => open(const CoachScreen()),
              ),
              if (coachSettings != null) ...[
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.tune_rounded),
                  title: Text(context.tr('Charges et préférences')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => open(const CoachSettingsScreen()),
                ),
              ],
            ],
          ),
        ),
      ],
      if (showPhotos || showWallet) ...[
        title(context.tr('Scanner et Wallet')),
        if (showPhotos) const PhotoSettings(),
        if (showWallet)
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
      if (cloud != null &&
          matches([
            context.tr('Sauvegarde et confidentialité'),
            context.tr('Sauvegarde et restauration'),
            context.tr('Synchronisation entre appareils'),
          ]))
        Card(
          child: SettingsAction(
            icon: Icons.cloud_outlined,
            title: context.tr('Sauvegarde et confidentialité'),
            detail: context.tr('Que puis-je restaurer ?'),
            onTap: () => open(
              Scaffold(
                appBar: AppBar(
                  title: Text(context.tr('Sauvegarde et confidentialité')),
                ),
                body: SafeArea(
                  child: ListView(
                    padding: pageInsets(context),
                    children: const [BackupPanel(expanded: true)],
                  ),
                ),
              ),
            ),
          ),
        ),
      if (matches([
        context.tr('Confidentialité'),
        context.tr('Données et sécurité'),
        context.tr('Données locales'),
        context.tr('Alertes du Coach'),
        context.tr('Sur cet appareil'),
      ])) ...[
        title(context.tr('Confidentialité')),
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
                    'Les charges du Coach et l’historique Wallet sont propres à ce profil sur cet appareil.',
                  ),
                ),
              if (coach != null)
                SettingsAction(
                  icon: Icons.notifications_none_rounded,
                  tint: categoryBackgroundColor('Transport'),
                  title: context.tr('Alertes du Coach'),
                  onTap: coachSettings == null
                      ? null
                      : () => open(const CoachSettingsScreen()),
                  detail: context.tr(
                    'Une alerte par jour et par profil si vous dépassez le budget du jour ou atteignez un seuil par catégorie.',
                  ),
                ),
            ],
          ),
        ),
      ],
      if (logout &&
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
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
                          onChanged: (value) =>
                              setState(() => query = normalizeSearch(value)),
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
