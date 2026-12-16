import 'package:flutter/material.dart';

import '../theme/category_style.dart';

/// Displays a selectable expense category.
/// Uses the shared category colors and icons.
class CategoryChip extends StatelessWidget {
  final String name;
  final bool selected;
  final VoidCallback onTap;

  const CategoryChip({
    super.key,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = categoryColor(name);
    final icon = categoryIcon(name);

    return FilterChip(
      label: Text(name),

      avatar: Icon(icon, color: color, size: 18),

      selected: selected,

      onSelected: (_) {
        onTap();
      },

      selectedColor: color.withValues(alpha: 0.15),

      backgroundColor: Theme.of(context).colorScheme.surface,

      checkmarkColor: color,

      labelStyle: TextStyle(
        color: color,
        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
      ),

      side: BorderSide(color: selected ? color : color.withValues(alpha: 0.30)),

      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }
}
