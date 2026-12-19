import '../language.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../theme/app_theme.dart';

class ThemeModeTile extends StatelessWidget {
  const ThemeModeTile({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThemeProvider>();
    final styles = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(kSpace16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(context.tr('Apparence'), style: styles.titleMedium),
          ),
          const SizedBox(height: kSpace4),
          Reveal(
            key: ValueKey(provider.mode),
            distance: 3,
            child: Text(switch (provider.mode) {
              ThemeMode.system => context.tr('Suit le thème de l’appareil'),
              ThemeMode.light => context.tr('Thème clair sélectionné'),
              ThemeMode.dark => context.tr('Thème sombre sélectionné'),
            }, style: styles.bodySmall),
          ),
          const SizedBox(height: kSpace16),
          LayoutBuilder(
            builder: (context, constraints) {
              final labelSize = MediaQuery.textScalerOf(context)
                  .scale(styles.labelLarge!.fontSize!);
              // Trois segments de largeur égale, avec icône et libellé.
              final vertical = constraints.maxWidth < 3 * (60 + 7 * labelSize);
              return SegmentedButton<ThemeMode>(
                direction: vertical ? Axis.vertical : Axis.horizontal,
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: Theme.of(context).colorScheme.onSurface,
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  selectedForegroundColor: Theme.of(context)
                      .colorScheme
                      .onSecondaryContainer,
                  selectedBackgroundColor: Theme.of(context)
                      .colorScheme
                      .secondaryContainer,
                  shape: RoundedRectangleBorder(borderRadius: AppRadii.field),
                ),
                segments: [
                  ButtonSegment(
                    value: ThemeMode.light,
                    tooltip: context.tr('Utiliser le thème clair'),
                    icon: Icon(Icons.light_mode_outlined),
                    label: Text(context.tr('Clair')),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    tooltip: context.tr('Utiliser le thème sombre'),
                    icon: Icon(Icons.dark_mode_outlined),
                    label: Text(context.tr('Sombre')),
                  ),
                  ButtonSegment(
                    value: ThemeMode.system,
                    tooltip: context.tr('Suivre le thème de l’appareil'),
                    icon: Icon(Icons.settings_brightness_outlined),
                    label: Text(context.tr('Système')),
                  ),
                ],
                selected: {provider.mode},
                onSelectionChanged: (selection) async {
                  final mode = selection.single;
                  final saved = await provider.setMode(mode);
                  if (!saved && context.mounted && provider.mode == mode) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          context.tr(
                            'Thème appliqué, mais la préférence n’a pas pu être enregistrée.',
                          ),
                        ),
                      ),
                    );
                  }
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
