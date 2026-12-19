import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Displays an informative message when no data is available.
/// An optional action allows the user to continue.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(kSpace24),

        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Reveal(
              child: Icon(
                icon,
                size: 64,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),

            const SizedBox(height: kSpace16),

            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),

            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: kSpace24),

              ElevatedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
