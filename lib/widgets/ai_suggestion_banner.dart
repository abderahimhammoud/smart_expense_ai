import '../language.dart';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../models/classification_result.dart';

class AiSuggestionBanner extends StatelessWidget {
  final ClassificationResult result;
  final VoidCallback onAccept;
  final VoidCallback onChange;

  const AiSuggestionBanner({
    super.key,
    required this.result,
    required this.onAccept,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.ai,
        borderRadius: AppRadii.field,
      ),
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                '${context.tr('Suggestion')} : ${context.tr(result.category)}',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: AppColors.ink),
              ),
            ),
            const SizedBox(height: kSpace4),
            Text(
              result.matchedKeyword == null
                  ? context.tr(
                      'Classification locale · aucune règle correspondante',
                    )
                  : '${result.isUserRule ? context.tr('Règle personnelle') : context.tr('Règle locale')} · « ${result.matchedKeyword} »',
              style: const TextStyle(color: AppColors.ink),
            ),
            const SizedBox(height: kSpace8),
            Wrap(
              spacing: kSpace8,
              runSpacing: kSpace4,
              children: [
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.ink,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: onAccept,
                  child: Text(context.tr('Appliquer')),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: AppColors.ink),
                  onPressed: onChange,
                  child: Text(context.tr('Changer')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
