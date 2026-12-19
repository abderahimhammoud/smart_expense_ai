import '../language.dart';

import 'package:flutter/material.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';

class ModernBottomNav extends StatelessWidget {
  const ModernBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.onAdd,
  }) : assert(selectedIndex >= 0 && selectedIndex < 4);

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final VoidCallback onAdd;

  static const _tabs = [
    (Icons.home_outlined, Icons.home, 'Accueil', 'Accueil'),
    (Icons.receipt_long_outlined, Icons.receipt_long, 'Dépenses', 'Dépenses'),
    (Icons.bar_chart_outlined, Icons.bar_chart, 'Statistiques', 'Stats'),
    (Icons.settings_outlined, Icons.settings, 'Paramètres', 'Réglages'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final motion = !AppMotion.reduced(context);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.all(kSpace8),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Material(
            color: colors.surface,
            surfaceTintColor: AppColors.transparent,
            elevation: 4,
            shadowColor: AppColors.shadow,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.card,
              side: BorderSide(color: colors.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: LayoutBuilder(
              builder: (context, constraints) {
                const buttonSize = 56.0;
                final tabWidth = (constraints.maxWidth - buttonSize) / 4;
                final scaler = MediaQuery.textScalerOf(context);
                // Keep full names available to assistive technology at every size.
                final labels = tabWidth >= scaler.scale(58);
                final compact = tabWidth < scaler.scale(80);
                return SizedBox(
                  height: labels
                      ? 72 + (scaler.scale(12) - 12).clamp(0, 24)
                      : 72,
                  child: Row(
                    children: [
                      for (int i = 0; i < _tabs.length; i++) ...[
                        if (i == 2)
                          Semantics(
                            label: context.tr('Ajouter une dépense'),
                            button: true,
                            child: Tooltip(
                              message: context.tr('Ajouter une dépense'),
                              excludeFromSemantics: true,
                              child: FloatingActionButton(
                                heroTag: 'home_shell_add_expense',
                                shape: const CircleBorder(),
                                backgroundColor: colors.primary,
                                foregroundColor: colors.onPrimary,
                                elevation: 0,
                                highlightElevation: motion ? 3 : 0,
                                splashColor: motion
                                    ? null
                                    : AppColors.transparent,
                                onPressed: () {
                                  AppMotion.feedback(context, confirm: true);
                                  onAdd();
                                },
                                child: const Icon(Icons.add, size: 28),
                              ),
                            ),
                          ),
                        Expanded(
                          child: _destination(context, i, labels, compact),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _destination(
    BuildContext context,
    int index,
    bool labels,
    bool compact,
  ) {
    final (icon, activeIcon, title, short) = _tabs[index];
    final name = context.tr(title), shortName = context.tr(short);
    final active = selectedIndex == index;
    final theme = NavigationBarTheme.of(context);
    final colors = Theme.of(context).colorScheme;
    final states = <WidgetState>{if (active) WidgetState.selected};
    final reduce = AppMotion.reduced(context);
    return Semantics(
      label: name,
      selected: active,
      button: true,
      child: Tooltip(
        message: name,
        excludeFromSemantics: true,
        child: InkWell(
          onTap: () => onDestinationSelected(index),
          borderRadius: AppRadii.field,
          splashFactory: reduce ? NoSplash.splashFactory : null,
          child: ExcludeSemantics(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: AppMotion.duration(context),
                  curve: AppMotion.enter,
                  width: active ? 48 : 32,
                  height: kSpace32,
                  // Synchroniser l’encre et son fond, seule la largeur est interpolée.
                  decoration: active
                      ? ShapeDecoration(
                          color:
                              theme.indicatorColor ?? colors.secondaryContainer,
                          shape: const StadiumBorder(),
                        )
                      : null,
                  child: AnimatedScale(
                    scale: active && !reduce ? 1.08 : 1,
                    duration: AppMotion.duration(context, AppMotion.fast),
                    curve: AppMotion.enter,
                    child: Icon(
                      active ? activeIcon : icon,
                      color: theme.iconTheme?.resolve(states)?.color,
                    ),
                  ),
                ),
                if (labels) ...[
                  const SizedBox(height: kSpace4),
                  Text(
                    compact ? shortName : name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.labelTextStyle?.resolve(states),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
