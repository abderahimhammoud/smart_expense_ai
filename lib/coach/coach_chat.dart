import '../language.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'models.dart';

class CoachBubble extends StatelessWidget {
  const CoachBubble(this.message, {super.key, required this.latest});
  final ChatMessage message;
  final bool latest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final user = message.role == 'user';
    final source = user
        ? context.tr('Vous')
        : message.source == Source.online
        ? context.tr('OpenAI · Vérifiez les montants')
        : context.tr('Analyse locale');
    return Semantics(
      container: true,
      liveRegion: latest && !user,
      child: Align(
        alignment: user
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: user ? 0.82 : 0.94,
          child: Align(
            alignment: user
                ? AlignmentDirectional.centerEnd
                : AlignmentDirectional.centerStart,
            child: Reveal(
              enabled: user || latest,
              child: Container(
                margin: const EdgeInsets.only(top: kSpace12),
                padding: const EdgeInsets.all(kSpace16),
                decoration: BoxDecoration(
                  color: user ? colors.primary : colors.surface,
                  border: !user && colors.brightness == Brightness.dark
                      ? Border.all(color: colors.tertiary.withValues(alpha: .4))
                      : null,
                  borderRadius: AppRadii.card,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (user)
                      Semantics(
                        label: source,
                        child: Text(
                          message.text,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: colors.onPrimary,
                          ),
                        ),
                      )
                    else ...[
                      Row(
                        children: [
                          const CircleAvatar(
                            radius: 16,
                            backgroundColor: AppColors.ai,
                            foregroundColor: AppColors.ink,
                            child: Icon(Icons.auto_awesome, size: 18),
                          ),
                          const SizedBox(width: kSpace8),
                          Expanded(
                            child: Text(
                              source,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: colors.brightness == Brightness.dark
                                    ? colors.tertiary
                                    : null,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: context.tr('Copier la réponse'),
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: message.text),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(context.tr('Réponse copiée')),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.copy_rounded, size: 19),
                          ),
                        ],
                      ),
                      const SizedBox(height: kSpace8),
                      Text(message.text, style: theme.textTheme.bodyLarge),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CoachComposer extends StatelessWidget {
  const CoachComposer({
    required this.controller,
    required this.onSend,
    required this.busy,
    required this.compact,
    super.key,
  });
  final TextEditingController controller;
  final VoidCallback onSend;
  final bool busy, compact;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: kSpace12,
          vertical: compact ? 0 : kSpace8,
        ),
        child: Row(
          children: [
            Expanded(
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(
                    LogicalKeyboardKey.enter,
                    includeRepeats: false,
                  ): onSend,
                  const SingleActivator(
                    LogicalKeyboardKey.numpadEnter,
                    includeRepeats: false,
                  ): onSend,
                },
                child: TextField(
                  controller: controller,
                  maxLength: 300,
                  maxLines: compact ? 1 : 4,
                  minLines: 1,
                  textInputAction: TextInputAction.send,
                  onEditingComplete: controller.clearComposing,
                  onSubmitted: (_) => onSend(),
                  buildCounter:
                      (
                        context, {
                        required currentLength,
                        required isFocused,
                        required maxLength,
                      }) => currentLength < 250 || compact
                      ? null
                      : Text('$currentLength / $maxLength'),
                  decoration: InputDecoration(
                    hintText: context.tr('Votre question'),
                    isDense: true,
                    contentPadding: EdgeInsets.all(kSpace12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: kSpace8),
            ValueListenableBuilder(
              valueListenable: controller,
              builder: (context, v, _) => IconButton.filled(
                tooltip: context.tr('Envoyer'),
                onPressed: busy || v.text.trim().isEmpty ? null : onSend,
                icon: const Icon(Icons.arrow_upward_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
