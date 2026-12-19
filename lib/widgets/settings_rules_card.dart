import '../language.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_category.dart';
import '../models/category_rule.dart';
import '../providers/rules_provider.dart';
import '../theme/app_theme.dart';
import '../theme/category_style.dart';
import 'settings_action.dart';

class SettingsRulesCard extends StatelessWidget {
  const SettingsRulesCard({super.key});
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RulesProvider>();
    final rules = provider.rules.where((r) => r.isUser).toList();
    final owner = provider.userId;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsAction(
            icon: Icons.auto_awesome_motion_outlined,
            title: context.tr('Règles personnelles'),
            detail: rules.isEmpty
                ? context.tr('Aucune règle personnalisée.')
                : rules.length == 1
                ? context.tr('1 règle personnalisée')
                : context
                      .tr('{count} règles personnalisées')
                      .replaceAll('{count}', rules.length.toString()),
            tint: categoryBackgroundColor('Transport'),
          ),
          for (final rule in rules)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: kSpace12,
                vertical: kSpace4,
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: categoryBackgroundColor(rule.category),
                    child: Icon(
                      categoryIcon(rule.category),
                      size: 18,
                      color: categoryForegroundColor,
                    ),
                  ),
                  const SizedBox(width: kSpace12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rule.keyword,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          context.tr(rule.category),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  ConfirmAction(
                    key: ValueKey(rule),
                    compact: true,
                    label: context
                        .tr('Supprimer la règle {word}')
                        .replaceAll('{word}', rule.keyword),
                    question: context.tr('Supprimer cette règle ?'),
                    detail: context
                        .tr(
                          '« {word} » ne sera plus associé à {category} par cette règle. Les dépenses existantes seront conservées.',
                        )
                        .replaceAll('{category}', context.tr(rule.category))
                        .replaceAll('{word}', rule.keyword),
                    action: context.tr('Supprimer'),
                    onConfirm: () {
                      if (provider.userId == owner) provider.removeRule(rule);
                    },
                  ),
                ],
              ),
            ),
          TextButton.icon(
            onPressed: () => openSettingsSheet(
              context,
              _RuleEditor(provider: provider, owner: owner),
            ),
            icon: const Icon(Icons.add),
            label: Text(context.tr('Ajouter une règle')),
          ),
          if (rules.length > 1)
            ConfirmAction(
              label: context.tr('Réinitialiser les règles'),
              question: context.tr('Supprimer toutes vos règles ?'),
              detail: context.tr(
                'Seules les règles par défaut resteront disponibles. Vos dépenses ne changeront pas.',
              ),
              action: context.tr('Réinitialiser'),
              onConfirm: () {
                if (owner == provider.userId) provider.resetDefaults();
              },
            ),
        ],
      ),
    );
  }
}

class _RuleEditor extends StatefulWidget {
  const _RuleEditor({required this.provider, required this.owner});
  final RulesProvider provider;
  final String? owner;
  @override
  State<_RuleEditor> createState() => _RuleEditorState();
}

class _RuleEditorState extends State<_RuleEditor> {
  String keyword = '';
  String category = AppCategory.names.first;
  String? error;
  bool done = false;
  void save() {
    if (done || ModalRoute.of(context)?.isCurrent != true) return;
    if (widget.provider.userId != widget.owner) {
      Navigator.pop(context);
      return;
    }
    if (widget.provider.addUserRule(
      CategoryRule(keyword: keyword, category: category, isUser: true),
    )) {
      done = true;
      Navigator.pop(context);
    } else {
      setState(
        () => error = context.tr('Mot-clé invalide ou règle déjà existante.'),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        context.tr('Nouvelle règle'),
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: kSpace16),
      TextField(
        decoration: InputDecoration(
          labelText: context.tr('Mot-clé'),
          errorText: error,
          errorMaxLines: 6,
        ),
        textInputAction: TextInputAction.next,
        onChanged: (v) {
          keyword = v;
          if (error != null) setState(() => error = null);
        },
      ),
      const SizedBox(height: kSpace16),
      DropdownButtonFormField<String>(
        initialValue: category,
        isExpanded: true,
        itemHeight: null,
        decoration: InputDecoration(labelText: context.tr('Catégorie')),
        items: [
          for (final name in AppCategory.names)
            DropdownMenuItem(value: name, child: Text(context.tr(name))),
        ],
        onChanged: (v) {
          if (v != null) {
            setState(() {
              category = v;
              error = null;
            });
          }
        },
      ),
      const SizedBox(height: kSpace16),
      FilledButton(onPressed: save, child: Text(context.tr('Enregistrer'))),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.tr('Annuler')),
      ),
    ],
  );
}
