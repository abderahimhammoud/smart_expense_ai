import 'package:flutter/material.dart';

import '../services/budget_calc.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class FinancialOverviewCard extends StatefulWidget {
  const FinancialOverviewCard({super.key, required this.info});
  final BudgetInfo info;

  @override
  State<FinancialOverviewCard> createState() => _FinancialOverviewCardState();
}

class _FinancialOverviewCardState extends State<FinancialOverviewCard> {
  bool _hidden = false;

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final foreground = dark ? colors.onPrimaryContainer : colors.onSurface;
    final styles = Theme.of(context).textTheme;
    final text = dark
        ? styles.apply(bodyColor: foreground, displayColor: foreground)
        : styles;
    Widget amount(double? value, TextStyle? style) {
      if (value == null) return Text('Non défini', style: style);
      if (_hidden) {
        return Text('••••', semanticsLabel: 'Montant masqué', style: style);
      }
      return TweenAnimationBuilder<double>(
        key: ValueKey(value),
        duration: AppMotion.duration(context),
        tween: Tween(begin: .55, end: 1),
        builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
        child: FittedBox(
          alignment: Alignment.centerLeft,
          fit: BoxFit.scaleDown,
          child: Text(formatMad(value), style: style),
        ),
      );
    }

    Widget metric(String label, double? value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.bodySmall),
        const SizedBox(height: kSpace4),
        amount(value, text.titleMedium),
      ],
    );

    return Card(
      color: dark ? colors.primaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          kSpace20,
          kSpace12,
          kSpace16,
          kSpace20,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  decoration: const BoxDecoration(
                    color: AppColors.lime,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(kSpace8),
                  child: const Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 20,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(width: kSpace12),
                Expanded(
                  child: Text('Budget restant', style: text.titleMedium),
                ),
                IconButton(
                  tooltip: _hidden
                      ? 'Afficher les montants'
                      : 'Masquer les montants',
                  onPressed: () => setState(() => _hidden = !_hidden),
                  icon: Icon(
                    _hidden
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: dark ? foreground : colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: kSpace4),
            amount(
              info.remaining,
              info.hasBudget
                  ? text.displaySmall?.copyWith(
                      color: info.isExceeded
                          ? (dark ? AppColors.errorOnLime : colors.error)
                          : foreground,
                    )
                  : text.headlineSmall,
            ),
            Divider(
              height: kSpace32,
              color: dark ? foreground.withValues(alpha: .22) : null,
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: kSpace12,
              runSpacing: kSpace12,
              children: [
                metric('Total dépensé', info.spent),
                metric('Budget mensuel', info.limit),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
