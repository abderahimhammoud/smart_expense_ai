import '../language.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../coach/coach_screen.dart';
import '../coach/provider.dart';
import '../routes.dart';
import '../theme/category_style.dart';
import '../theme/app_theme.dart';
import '../photo_expense/photo_provider.dart';
import '../photo_expense/photo_screen.dart';
import '../wallet_capture/capture_provider.dart';
import '../wallet_capture/wallet_capture_screen.dart';

class QuickActions extends StatelessWidget {
  const QuickActions({super.key, this.onExpenses, this.onStats, this.onBudget});
  final VoidCallback? onExpenses;
  final VoidCallback? onStats;
  final VoidCallback? onBudget;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    final actions = <(String, IconData, Color, VoidCallback)>[
      (
        context.tr('Ajouter'),
        Icons.add_rounded,
        AppColors.lime,
        () => Navigator.pushNamed(context, Routes.form),
      ),
      if (onExpenses != null)
        (
          context.tr('Liste'),
          Icons.receipt_long_rounded,
          categoryBackgroundColor('Transport'),
          onExpenses!,
        ),
      if (onStats != null)
        (
          context.tr('Stats'),
          Icons.donut_large_rounded,
          AppColors.ai,
          onStats!,
        ),
      if (onBudget != null)
        (
          context.tr('Budget'),
          Icons.savings_outlined,
          categoryBackgroundColor('Alimentation'),
          onBudget!,
        ),
      if (kIsWeb || context.read<PhotoExpenseProvider?>() != null)
        (
          context.tr('Scanner'),
          Icons.document_scanner_outlined,
          categoryBackgroundColor('Loisirs'),
          () => openScanner(context),
        ),
      if (context.read<CoachProvider?>() != null)
        (
          context.tr('Coach'),
          Icons.insights_rounded,
          AppColors.ai,
          () => open(const CoachScreen()),
        ),
      if (context.read<CaptureProvider?>() != null)
        (
          context.tr('Wallet'),
          Icons.wallet_outlined,
          categoryBackgroundColor('Santé'),
          () => open(const WalletCaptureScreen()),
        ),
    ];
    return LayoutBuilder(
      builder: (context, bounds) {
        final count =
            (bounds.maxWidth / MediaQuery.textScalerOf(context).scale(70))
                .floor()
                .clamp(1, actions.length);
        return Wrap(
          runSpacing: kSpace8,
          children: [
            for (final (label, icon, color, onTap) in actions)
              SizedBox(
                width: bounds.maxWidth / count,
                child: TextButton(
                  onPressed: onTap,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.onSurface,
                    padding: const EdgeInsets.symmetric(vertical: kSpace8),
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadii.field,
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(kSpace12),
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: AppRadii.field,
                        ),
                        child: Icon(
                          icon,
                          color: categoryForegroundColor,
                          size: kSpace24,
                        ),
                      ),
                      const SizedBox(height: kSpace4),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
