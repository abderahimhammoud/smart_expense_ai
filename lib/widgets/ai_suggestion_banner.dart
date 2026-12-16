import 'package:flutter/material.dart';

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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Suggestion : ${result.category}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),

            if (result.matchedKeyword != null)
              Text(
                'Règle : « ${result.matchedKeyword} » '
                '→ ${result.category}',
              )
            else
              const Text('Aucune règle ne correspond'),

            const SizedBox(height: 12),

            const Row(
              children: [
                Icon(Icons.info_outline, size: 18),
                SizedBox(width: 8),
                Expanded(
                  child: Text('Simulation locale — résultat illustratif'),
                ),
              ],
            ),

            const SizedBox(height: 8),

            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: onAccept,
                    child: const Text('Accepter'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onChange,
                    child: const Text('Changer'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
