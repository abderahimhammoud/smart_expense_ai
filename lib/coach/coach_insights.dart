part of 'coach_screen.dart';

class _Insights extends StatefulWidget {
  const _Insights();
  @override
  State<_Insights> createState() => _InsightsState();
}

class _InsightsState extends State<_Insights> {
  String amount = '';
  @override
  Widget build(BuildContext context) {
    final coach = context.watch<CoachProvider>();
    final a = coach.info;
    final data = coach.context;
    final theme = Theme.of(context).textTheme;
    final value = double.tryParse(amount.replaceAll(',', '.'));
    final total = StatsService.total(data.current);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: ExpansionTile(
            expansionAnimationStyle: AppMotion.overlay(context),
            title: Text(context.tr('Mon mois en détail')),
            subtitle: const _Allowance(),
            childrenPadding: const EdgeInsets.all(kSpace16),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                fillMessage(context.tr('Dépenses enregistrées · {0}'), [
                  formatMad(total),
                ]),
                style: theme.titleMedium,
              ),
              if (a.limit != null)
                Text(
                  fillMessage(context.tr('Budget mensuel · {0}'), [
                    formatMad(a.limit!),
                  ]),
                ),
              if (total > 0)
                ExpenseDonutChart(
                  categories: StatsService.topCategories(
                    data.current,
                    data.totals.length,
                  ),
                  total: total,
                ),
              if (a.limit == null)
                TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SettingsScreen()),
                  ),
                  child: Text(
                    context.tr('Définir le budget dans les paramètres'),
                  ),
                )
              else
                Text(
                  fillMessage(
                    context.tr('Budget restant après charges : {0}'),
                    [formatMad(a.remaining)],
                  ),
                ),
              Text(
                fillMessage(context.tr('Jours restants : {0}'), [a.daysLeft]),
              ),
              Text(
                fillMessage(context.tr('Charges fixes restantes : {0}'), [
                  formatMad(a.fixedRemaining),
                ]),
              ),
              Text(
                a.projectedEndOfMonth == null
                    ? context.tr('Aucune dépense ce mois-ci.')
                    : fillMessage(
                        context.tr('Projection de fin de mois : {0}'),
                        [formatMad(a.projectedEndOfMonth!)],
                      ),
              ),

              Text(context.tr('Conseils'), style: theme.titleLarge),
              const AiBadge(AiKind.statistical),
              if (coach.tips.isEmpty)
                Text(context.tr('Aucun conseil pour le moment.')),
              for (final tip in coach.localizedTips(context.appLocale))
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
                                    '${context.tr(e.key)} : ${e.value.toStringAsFixed(e.value is int ? 0 : 2).replaceAll('.', ',')}',
                              )
                              .join(' · '),
                        ),
                        if (tip.estimatedSavingMad > 0 && tip.ruleId != 'R7')
                          Text(
                            fillMessage(context.tr('Économie estimée : {0}'), [
                              formatMad(tip.estimatedSavingMad),
                            ]),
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
                                  context.tr(
                                    later ? 'Plus tard (3 jours)' : 'Ignorer',
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: kSpace12),
        Text(context.tr('Puis-je me permettre… ?'), style: theme.titleMedium),
        const SizedBox(height: 12),
        TextField(
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText:
                MediaQuery.sizeOf(context).width <
                    MediaQuery.textScalerOf(context).scale(200)
                ? context.tr('Montant')
                : context.tr('Montant de l’achat'),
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
                    ? purchaseText(a, value, locale: context.appLocale)
                    : context.tr('Saisissez un montant positif.'),
              ),
            ),
          ),
      ],
    );
  }
}
