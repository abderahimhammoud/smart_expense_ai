import '../language.dart';

import 'package:flutter/material.dart';

import '../services/classifier_service.dart';

/// Returns the first meaningful, normalized word from an expense description.
String suggestedRuleKeyword(String description) {
  const ignoredWords = {
    'a',
    'au',
    'aux',
    'de',
    'des',
    'du',
    'en',
    'et',
    'la',
    'le',
    'les',
    'un',
    'une',
    'pour',
    'chez',
    'dans',
    'avec',
  };
  for (final word in normalize(description).split(' ')) {
    if (word.isNotEmpty && !ignoredWords.contains(word)) return word;
  }
  return '';
}

/// Checkbox and editable keyword field for saving a categorization rule.
class RememberRuleOption extends StatefulWidget {
  final String suggestedKeyword;
  final ValueChanged<String?> onChanged;

  const RememberRuleOption({
    super.key,
    required this.suggestedKeyword,
    required this.onChanged,
  });

  @override
  State<RememberRuleOption> createState() => _RememberRuleOptionState();
}

class _RememberRuleOptionState extends State<RememberRuleOption> {
  late final TextEditingController _keywordController;
  bool _enabled = false;

  @override
  void initState() {
    super.initState();
    _keywordController = TextEditingController(text: widget.suggestedKeyword);
  }

  @override
  void dispose() {
    _keywordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(context.tr('Mémoriser cette règle')),
        value: _enabled,
        onChanged: (value) {
          setState(() => _enabled = value ?? false);
          widget.onChanged(_enabled ? _keywordController.text.trim() : null);
        },
      ),
      if (_enabled)
        TextField(
          controller: _keywordController,
          onChanged: (value) => widget.onChanged(value.trim()),
          decoration: InputDecoration(
            labelText: context.tr('Mot-clé'),
            border: OutlineInputBorder(),
          ),
        ),
    ],
  );
}
