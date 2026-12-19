import '../language.dart';

import 'package:flutter/material.dart';

import '../services/cloud_session.dart';

import 'package:provider/provider.dart';
import 'package:smart_expense_ai/coach/models.dart';
import 'package:smart_expense_ai/coach/intent.dart';
import 'package:smart_expense_ai/coach/provider.dart';
import 'package:smart_expense_ai/coach/settings_screen.dart';
import 'package:smart_expense_ai/screens/settings_screen.dart';
import 'package:smart_expense_ai/utils/formatters.dart';

import '../services/stats_service.dart';
import '../theme/app_theme.dart';
import '../widgets/expense_donut_chart.dart';
import 'coach_chat.dart';
part 'coach_insights.dart';

enum AiKind { statistical, cloud }

class AiBadge extends StatelessWidget {
  final AiKind kind;
  const AiBadge(this.kind, {super.key});
  @override
  Widget build(BuildContext context) => Text(
    kind == AiKind.cloud
        ? context.tr('OpenAI · Vérifiez les montants avant de décider.')
        : context.tr('Conseils automatiques (règles locales)'),
    style: Theme.of(context).textTheme.labelMedium,
  );
}

class CoachCard extends StatelessWidget {
  final String month;
  const CoachCard({super.key, required this.month});
  @override
  Widget build(BuildContext context) {
    final coach = context.watch<CoachProvider?>();
    if (coach == null || monthKey(coach.context.now) != month) {
      return const SizedBox.shrink();
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.insights_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.tr('Coach budgétaire'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const _Allowance(),
            if (coach.tips.isNotEmpty) Text(coach.tips.first.text),
            const AiBadge(AiKind.statistical),
            TextButton.icon(
              icon: const Icon(Icons.insights),
              label: Text(context.tr('Ouvrir le coach')),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CoachScreen()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Allowance extends StatelessWidget {
  const _Allowance();
  @override
  Widget build(BuildContext context) {
    final a = context.watch<CoachProvider>().info;
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final danger = dark ? colors.error : Colors.red;
    final color = a.mode == CoachMode.overBudget
        ? danger
        : switch (a.status) {
            CoachStatus.green => dark ? colors.budgetSuccess : Colors.green,
            CoachStatus.orange => dark ? colors.budgetWarning : Colors.orange,
            CoachStatus.red => danger,
          };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          dailyText(a, translate: context.tr),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (a.limit != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(
              semanticsLabel: a.leftToday < 0
                  ? context.tr('Budget du jour dépassé')
                  : a.status == CoachStatus.orange
                  ? context.tr('Moins de 30 % disponibles')
                  : context.tr('Part du budget quotidien utilisée'),
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
              color: color,
              backgroundColor: color.withValues(alpha: .22),
              value: a.dailyAllowance <= 0
                  ? 1
                  : (a.spentToday / a.dailyAllowance).clamp(0.0, 1.0),
            ),
          ),
      ],
    );
  }
}

class CoachScreen extends StatelessWidget {
  const CoachScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final id = context.select<CoachProvider, Object>((c) => c.conversationId);
    return _Conversation(key: ObjectKey(id));
  }
}

class _Conversation extends StatefulWidget {
  const _Conversation({super.key});
  @override
  State<_Conversation> createState() => _ConversationState();
}

class _ConversationState extends State<_Conversation> {
  final question = TextEditingController();
  final scroll = ScrollController();
  bool follow = true;
  ChatMessage? last;
  @override
  void dispose() {
    question.dispose();
    scroll.dispose();
    super.dispose();
  }

  void bottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scroll.hasClients || !follow) return;
      final end = scroll.position.maxScrollExtent;
      final duration = AppMotion.duration(context);
      if (duration == Duration.zero) {
        scroll.jumpTo(end);
      } else {
        scroll.animateTo(end, duration: duration, curve: AppMotion.enter);
      }
    });
  }

  void send([String? suggestion]) {
    final coach = context.read<CoachProvider>();
    final text = suggestion ?? question.text;
    if (text.trim().isEmpty ||
        coach.sending ||
        question.value.composing.isValid &&
            !question.value.composing.isCollapsed) {
      return;
    }
    if (suggestion == null) question.clear();
    if (coach.messages.isEmpty) follow = true;
    coach.ask(text, locale: context.appLocale);
  }

  Future<void> reset() async {
    final coach = context.read<CoachProvider>();
    final id = coach.conversationId;
    final ok = await showDialog<bool>(
      context: context,
      animationStyle: AppMotion.overlay(context),
      builder: (d) => AlertDialog(
        scrollable: true,
        title: Text(context.tr('Nouvelle conversation ?')),
        content: Text(
          context.tr(
            'Les messages temporaires et le brouillon seront effacés. Toute réponse en attente sera ignorée. Vos charges et préférences seront conservées.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(context.tr('Annuler')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(context.tr('Effacer les messages')),
          ),
        ],
      ),
    );
    if (mounted && ok == true && coach.conversationId == id) {
      coach.resetConversation();
    }
  }

  Future<void> toggleOnline(bool enable) async {
    final coach = context.read<CoachProvider>();
    if (!enable) {
      coach.setOnline(null);
      return;
    }
    final id = coach.conversationId;
    final session = context.read<CloudSession?>();
    final token = session?.token;
    if (session != null && token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            session.signedIn
                ? context.tr(
                    'Le coach en ligne est réservé aux comptes Premium.',
                  )
                : context.tr('Connectez-vous dans Paramètres → Mon profil.'),
          ),
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      animationStyle: AppMotion.overlay(context),
      builder: (dialog) => ListenableBuilder(
        listenable: coach,
        builder: (context, child) {
          if (coach.conversationId != id) {
            return AlertDialog(
              title: Text(context.tr('Session terminée')),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog),
                  child: Text(context.tr('Fermer')),
                ),
              ],
            );
          }
          return child!;
        },
        child: StatefulBuilder(
          builder: (context, update) => AlertDialog(
            title: Text(context.tr('Activer OpenAI ?')),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.tr(
                    'Pour vous répondre, le serveur transmet à OpenAI votre question et le résumé du compte actif (budget, dépenses du mois et du jour, catégories, jours restants, projection et disponible quotidien hors charges fixes). Les charges partagées, le solde net, les reçus et les messages précédents restent sur cet appareil. Évitez les données sensibles. Vous pouvez annuler ou désactiver ce mode à tout moment. Des frais API peuvent s’appliquer.',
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
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(context.tr('Activer')),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && confirmed == true && coach.conversationId == id) {
      if (token == session?.token) coach.setOnline(token);
    }
  }

  @override
  Widget build(BuildContext context) {
    final coach = context.watch<CoachProvider>();
    final messages = coach.messages;
    final pending = coach.pendingQuestion;
    final latest = pending ?? messages.lastOrNull;
    if (last != latest) {
      last = latest;
      if (latest != null && follow) bottom();
    }

    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: keyboard && MediaQuery.sizeOf(context).height < 500
          ? null
          : AppBar(
              titleSpacing: 0,
              title: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: AppColors.ai,
                      foregroundColor: AppColors.ink,
                      child: Icon(Icons.auto_awesome, size: 19),
                    ),
                    SizedBox(width: kSpace8),
                    Text(context.tr('Coach FinFloussi')),
                  ],
                ),
              ),
              actions: [
                if (latest != null)
                  IconButton(
                    tooltip: context.tr('Nouvelle conversation'),
                    onPressed: reset,
                    icon: const Icon(Icons.edit_square),
                  ),
                IconButton(
                  tooltip: context.tr('Charges et préférences'),
                  icon: const Icon(Icons.tune),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CoachSettingsScreen(),
                    ),
                  ),
                ),
              ],
            ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: LayoutBuilder(
              builder: (context, box) {
                final compact = box.maxHeight < 340;
                final composer = CoachComposer(
                  controller: question,
                  onSend: send,
                  busy: coach.sending,
                  compact: compact,
                );
                if (box.maxHeight < 115) {
                  return SingleChildScrollView(child: composer);
                }
                return Column(
                  children: [
                    Expanded(
                      child: Stack(
                        children: [
                          NotificationListener<UserScrollNotification>(
                            onNotification: (n) {
                              if (n.depth == 0) {
                                final near = n.metrics.extentAfter < 64;
                                if (near != follow) {
                                  setState(() => follow = near);
                                }
                              }
                              return false;
                            },
                            child: SingleChildScrollView(
                              controller: scroll,
                              padding: const EdgeInsets.all(kSpace16),
                              child: timeline(coach, messages, pending, latest),
                            ),
                          ),
                          if (!follow && latest != null)
                            Positioned(
                              bottom: 8,
                              right: 8,
                              child: IconButton.filled(
                                tooltip: context.tr('Derniers messages'),
                                onPressed: () {
                                  setState(() => follow = true);
                                  bottom();
                                },
                                icon: const Icon(Icons.arrow_downward),
                              ),
                            ),
                        ],
                      ),
                    ),
                    composer,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget timeline(
    CoachProvider coach,
    List<ChatMessage> messages,
    ChatMessage? pending,
    ChatMessage? latest,
  ) {
    final theme = Theme.of(context);
    final mode = coach.online ? 'En ligne autorisé' : 'Hors ligne';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          animationDuration: AppMotion.duration(context),
          borderRadius: AppRadii.field,
          color: coach.online
              ? AppColors.ai.withValues(alpha: .18)
              : theme.colorScheme.surface,
          child: coach.remote == null
              ? ListTile(
                  leading: Icon(Icons.shield_outlined),
                  title: Text(context.tr('Hors ligne · Sur cet appareil')),
                )
              : SwitchListTile(
                  title: Text(context.tr('Coach en ligne · OpenAI')),
                  subtitle: Text(context.tr(mode)),
                  value: coach.online,
                  onChanged: toggleOnline,
                ),
        ),
        const SizedBox(height: kSpace12),
        if (latest == null) ...[
          Container(
            decoration: const BoxDecoration(
              color: AppColors.ai,
              borderRadius: AppRadii.card,
            ),
            padding: const EdgeInsets.all(kSpace20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.ink,
                  size: 32,
                ),
                const SizedBox(height: kSpace12),
                Text(
                  context.tr('Bonjour !'),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: AppColors.ink,
                  ),
                ),
                Text(
                  coach.context.current.isEmpty
                      ? context.tr(
                          'Aucune dépense ce mois-ci. Simulez un achat ou vérifiez votre budget.',
                        )
                      : context.tr(
                          'Explorez vos dépenses, testez un achat ou estimez votre fin de mois.',
                        ),
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: kSpace12),
        ],
        const _Insights(),
        const SizedBox(height: kSpace20),
        Text(
          context.tr('Questions suggérées'),
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: kSpace8),
        LayoutBuilder(
          builder: (context, c) => Wrap(
            spacing: kSpace8,
            runSpacing: kSpace8,
            children: [
              for (final (i, q) in CoachIntentMatcher.examples.indexed)
                SizedBox(
                  width: c.maxWidth >= 520
                      ? (c.maxWidth - kSpace8) / 2
                      : c.maxWidth,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: theme.colorScheme.surface,
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppRadii.field,
                      ),
                      padding: const EdgeInsets.all(kSpace12),
                    ),
                    onPressed: coach.sending ? null : () => send(context.tr(q)),
                    child: Row(
                      children: [
                        Icon(
                          const [
                            Icons.today,
                            Icons.shopping_bag_outlined,
                            Icons.donut_large,
                            Icons.wallet_outlined,
                            Icons.lightbulb_outline,
                            Icons.trending_up,
                          ][i],
                        ),
                        const SizedBox(width: kSpace12),
                        Expanded(child: Text(context.tr(q))),
                        const Icon(Icons.north_east, size: 16),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: kSpace16),
        Text(
          coach.online
              ? context.tr(
                  'Chaque envoi partage la question et le résumé du mois avec OpenAI via le serveur.',
                )
              : context.tr('Vos questions restent sur cet appareil.'),
          style: theme.textTheme.bodySmall,
        ),
        Text(
          context.tr('Conversation temporaire · 20 derniers messages'),
          style: theme.textTheme.bodySmall,
        ),
        for (final m in [...messages, ?pending])
          CoachBubble(m, key: ObjectKey(m), latest: m == latest),
        if (coach.sending)
          Semantics(
            liveRegion: true,
            child: Column(
              children: [
                const SizedBox(height: kSpace12),
                if (!AppMotion.reduced(context))
                  const LinearProgressIndicator(),
                Text(context.tr('En attente de la réponse d’OpenAI…')),
              ],
            ),
          ),
        if (coach.networkNotice != null)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: kSpace12),
              child: Text(
                coach.networkNotice!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          ),
      ],
    );
  }
}
