import '../language.dart';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/category_style.dart';

class CategoryChip extends StatelessWidget {
  const CategoryChip({
    super.key,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final all = name == 'Toutes';
    final pastel = all
        ? colors.secondaryContainer
        : categoryBackgroundColor(name);
    return ExpenseFilterChip(
      label: context.tr(name),
      selected: selected,
      onTap: onTap,
      pastel: pastel,
      icon: all ? Icons.apps_rounded : categoryIcon(name),
    );
  }
}

/// La coche et le texte partagent la même largeur de mise en page pour que
/// les libellés sur plusieurs lignes restent visibles à 200 %.
class ExpenseFilterChip extends StatelessWidget {
  const ExpenseFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.pastel,
    this.icon,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? pastel;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fill = pastel ?? theme.colorScheme.secondaryContainer;
    return FilterChip(
      selected: selected,
      selectedColor: fill,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      side: BorderSide(
        color: selected ? categoryForegroundColor : theme.colorScheme.outline,
      ),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      chipAnimationStyle: ChipAnimationStyle(
        selectAnimation: AnimationStyle(
          duration: AppMotion.duration(context, AppMotion.fast),
          curve: AppMotion.enter,
        ),
      ),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selected)
            const Icon(
              Icons.check_rounded,
              size: 18,
              color: categoryForegroundColor,
            )
          else if (icon != null)
            CircleAvatar(
              radius: 10,
              backgroundColor: fill,
              child: Icon(icon, size: 15, color: categoryForegroundColor),
            ),
          if (selected || icon != null) const SizedBox(width: kSpace4),
          Flexible(
            child: Text(
              label,
              softWrap: true,
              maxLines: 4,
              style: theme.textTheme.labelLarge?.copyWith(
                color: selected
                    ? categoryForegroundColor
                    : theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
