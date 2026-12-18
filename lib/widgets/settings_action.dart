import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Le verrou couvre aussi le dialogue, pour éviter deux confirmations simultanées.
class ConfirmAction extends StatefulWidget {
  const ConfirmAction({
    super.key,
    required this.label,
    required this.question,
    required this.detail,
    required this.action,
    required this.onConfirm,
    this.icon,
    this.compact = false,
  });
  final String label, question, detail, action;
  final IconData? icon;
  final bool compact;
  final FutureOr<void> Function() onConfirm;
  @override
  State<ConfirmAction> createState() => _ConfirmActionState();
}

class _ConfirmActionState extends State<ConfirmAction> {
  bool busy = false;
  Future<void> run() async {
    if (busy) return;
    setState(() => busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final yes = await showDialog<bool>(
        context: context,
        animationStyle: AnimationStyle(
          duration: AppMotion.duration(context),
          reverseDuration: AppMotion.duration(context),
        ),
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(widget.question),
          content: Text(widget.detail),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error,
                foregroundColor: Theme.of(ctx).colorScheme.onError,
              ),
              onPressed: () {
                if (ModalRoute.of(ctx)?.isCurrent == true) {
                  Navigator.pop(ctx, true);
                }
              },
              child: Text(widget.action),
            ),
          ],
        ),
      );
      if (yes == true && mounted) await widget.onConfirm();
    } catch (_) {
      if (messenger.mounted) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Impossible de terminer cette action. Réessayez.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    final icon = Icon(widget.icon ?? Icons.delete_outline_rounded);
    if (widget.compact) {
      return IconButton(
        onPressed: busy ? null : run,
        tooltip: widget.label,
        color: color,
        icon: icon,
      );
    }
    return TextButton.icon(
      onPressed: busy ? null : run,
      style: TextButton.styleFrom(
        foregroundColor: color,
        minimumSize: const Size(48, 48),
      ),
      icon: icon,
      label: Text(widget.label, textAlign: TextAlign.center),
    );
  }
}

class SettingsAction extends StatelessWidget {
  const SettingsAction({
    super.key,
    required this.icon,
    required this.title,
    required this.detail,
    this.onTap,
    this.tint = AppColors.lime,
  });
  final IconData icon;
  final String title, detail;
  final VoidCallback? onTap;
  final Color tint;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.field,
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: tint,
              foregroundColor: AppColors.ink,
              child: Icon(icon),
            ),
            const SizedBox(width: kSpace12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.titleMedium),
                  const SizedBox(height: kSpace4),
                  Text(detail, style: text.bodySmall),
                ],
              ),
            ),
            if (onTap != null) const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}

Future<void> openSettingsSheet(BuildContext context, Widget child) async {
  final duration = AppMotion.duration(context);
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 560),
    sheetAnimationStyle: AnimationStyle(
      duration: duration,
      reverseDuration: duration,
    ),
    builder: (ctx) => SafeArea(
      top: false,
      child: AnimatedPadding(
        duration: AppMotion.duration(ctx),
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(kSpace20),
          child: child,
        ),
      ),
    ),
  );
}
