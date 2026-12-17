import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/coach/models.dart';
import 'package:smart_expense_ai/coach/intent.dart';
import 'package:smart_expense_ai/coach/provider.dart';
import 'package:smart_expense_ai/coach/settings_screen.dart';
import 'package:smart_expense_ai/screens/settings_screen.dart';
import 'package:smart_expense_ai/utils/formatters.dart';

enum AiKind { statistical, cloud }

class AiBadge extends StatelessWidget {
  final AiKind kind;
  const AiBadge(this.kind, {super.key});
  @override
  Widget build(BuildContext context) => Text(
    kind == AiKind.cloud
        ? 'Reformulé par un service en ligne'
        : 'Conseils automatiques (règles locales)',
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
            const _Allowance(),
            if (coach.tips.isNotEmpty)
              Text(
                coach.tips.first.text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            const AiBadge(AiKind.statistical),
            TextButton.icon(
              icon: const Icon(Icons.insights),
              label: const Text('Ouvrir le coach'),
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
    final color = a.mode == CoachMode.overBudget
        ? Colors.red
        : switch (a.status) {
            CoachStatus.green => Colors.green,
            CoachStatus.orange => Colors.orange,
            CoachStatus.red => Colors.red,
          };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(dailyText(a), style: Theme.of(context).textTheme.titleLarge),
        if (a.limit != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(
              semanticsLabel: a.leftToday < 0
                  ? 'Budget du jour dépassé'
                  : a.status == CoachStatus.orange
                  ? 'Moins de 30 % disponibles'
                  : 'Part du budget quotidien utilisée',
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

class CoachScreen extends StatefulWidget {
  const CoachScreen({super.key});
  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends State<CoachScreen> {
  final question = TextEditingController();
  String amount = '';
  @override
  void dispose() {
    question.dispose();
    super.dispose();
  }

  void ask(String text) {
    context.read<CoachProvider>().ask(text);
    question.clear();
  }

  @override
  Widget build(BuildContext context) {
    final coach = context.watch<CoachProvider>();
    final a = coach.info;
    final value = double.tryParse(amount.replaceAll(',', '.'));
    final theme = Theme.of(context).textTheme;
    final messages = coach.messages;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Coach budgétaire'),
        actions: [
          IconButton(
            tooltip: 'Charges et préférences',
            icon: const Icon(Icons.tune),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CoachSettingsScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const _Allowance(),
            if (a.limit == null)
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                ),
                child: const Text('Définir le budget dans les paramètres'),
              )
            else
              Text('Budget restant après charges : ${formatMad(a.remaining)}'),
            Text('Jours restants : ${a.daysLeft}'),
            Text('Charges fixes restantes : ${formatMad(a.fixedRemaining)}'),
            Text(
              a.projectedEndOfMonth == null
                  ? 'Aucune dépense ce mois-ci.'
                  : 'Projection de fin de mois : ${formatMad(a.projectedEndOfMonth!)}',
            ),
            const Divider(height: 32),
            Text('Conseils', style: theme.titleLarge),
            const AiBadge(AiKind.statistical),
            if (coach.tips.isEmpty) const Text('Aucun conseil pour le moment.'),
            for (final tip in coach.tips)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tip.text, style: theme.titleMedium),
                      const SizedBox(height: 6),
                      Text(
                        tip.evidence.entries
                            .map(
                              (e) =>
                                  '${e.key} : ${e.value.toStringAsFixed(e.value is int ? 0 : 2).replaceAll('.', ',')}',
                            )
                            .join(' · '),
                      ),
                      if (tip.estimatedSavingMad > 0 && tip.ruleId != 'R7')
                        Text(
                          'Économie estimée : ${formatMad(tip.estimatedSavingMad)}',
                        ),
                      Wrap(
                        children: [
                          for (final later in [false, true])
                            TextButton(
                              onPressed: () => coach.settings.hide(
                                tip,
                                coach.context.now,
                                snooze: later,
                              ),
                              child: Text(
                                later ? 'Plus tard (3 jours)' : 'Ignorer',
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Text('Puis-je me permettre… ?', style: theme.titleLarge),
            const SizedBox(height: 12),
            TextField(
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Montant de l’achat',
                suffixText: 'MAD',
              ),
              onChanged: (s) => setState(() => amount = s),
            ),
            if (amount.isNotEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    value != null && value.isFinite && value > 0
                        ? purchaseText(a, value)
                        : 'Saisissez un montant positif.',
                  ),
                ),
              ),
            const Divider(height: 32),
            Text('Questions · hors ligne', style: theme.titleLarge),
            Wrap(
              spacing: 6,
              children: [
                for (final q in CoachIntentMatcher.examples)
                  ActionChip(label: Text(q), onPressed: () => ask(q)),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: question,
              maxLength: 300,
              onSubmitted: ask,
              decoration: InputDecoration(
                labelText: 'Votre question',
                suffixIcon: IconButton(
                  tooltip: 'Envoyer',
                  icon: const Icon(Icons.send),
                  onPressed: () => ask(question.text),
                ),
              ),
            ),
            for (int i = messages.length - 2; i >= 0; i -= 2)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(messages[i].text, style: theme.titleMedium),
                      Text(messages[i + 1].text),
                      AiBadge(
                        messages[i + 1].source == Source.online
                            ? AiKind.cloud
                            : AiKind.statistical,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
