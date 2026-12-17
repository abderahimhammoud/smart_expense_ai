import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../coach/coach_screen.dart';
import '../coach/provider.dart';
import '../theme/app_theme.dart';
import '../photo_expense/photo_provider.dart';
import '../photo_expense/photo_screen.dart';
import '../wallet_capture/capture_provider.dart';
import '../wallet_capture/wallet_capture_screen.dart';

class QuickActions extends StatelessWidget {
  const QuickActions({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    final actions = <(String, IconData, Color, VoidCallback)>[
      if (context.read<PhotoExpenseProvider?>() != null)
        (
          'Scanner',
          Icons.document_scanner_outlined,
          colors.primary,
          () => openScanner(context),
        ),
      if (context.read<CoachProvider?>() != null)
        (
          'Coach',
          Icons.insights_rounded,
          colors.secondary,
          () => open(const CoachScreen()),
        ),
      if (context.read<CaptureProvider?>() != null)
        (
          'Wallet',
          Icons.wallet_outlined,
          colors.budgetWarning,
          () => open(const WalletCaptureScreen()),
        ),
    ];
    if (actions.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (label, icon, color, onTap) in actions)
            Expanded(
              child: TextButton(
                onPressed: onTap,
                style: TextButton.styleFrom(
                  foregroundColor: colors.onSurface,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(icon, color: color, size: 24),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
