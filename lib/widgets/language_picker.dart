import 'package:flutter/material.dart';

import '../language.dart';

Future<bool> chooseLanguage(BuildContext context, AppLanguage language) async {
  FocusScope.of(context).unfocus();
  final code = await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                context.tr('Langue de l’application'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            for (final item in AppLanguage.names.entries)
              ListTile(
                title: Text(item.value),
                selected: language.locale.languageCode == item.key,
                trailing: language.locale.languageCode == item.key
                    ? const Icon(Icons.check_circle)
                    : null,
                onTap: () => Navigator.pop(ctx, item.key),
              ),
          ],
        ),
      ),
    ),
  );
  if (code == null || !context.mounted) return false;
  final saved = await language.select(code);
  if (!saved && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.tr('Impossible d’enregistrer la langue.')),
      ),
    );
  }
  return saved;
}
