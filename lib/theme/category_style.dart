import 'package:flutter/material.dart';

// Returns the color associated with an expense category.
Color categoryColor(String name) {
  switch (name) {
    case 'Transport':
      return const Color(0xFF2563EB);

    case 'Alimentation':
      return const Color(0xFFEA580C);

    case 'Études':
      return const Color(0xFF7C3AED);

    case 'Logement':
      return const Color(0xFF0F766E);

    case 'Loisirs':
      return const Color(0xFFDB2777);

    case 'Santé':
      return const Color(0xFFDC2626);

    case 'Communication':
      return const Color(0xFF0891B2);

    case 'Autres':
    default:
      return const Color(0xFF64748B);
  }
}

// Returns the icon associated with an expense category.
IconData categoryIcon(String name) {
  switch (name) {
    case 'Transport':
      return Icons.directions_bus;

    case 'Alimentation':
      return Icons.restaurant;

    case 'Études':
      return Icons.school;

    case 'Logement':
      return Icons.home;

    case 'Loisirs':
      return Icons.sports_esports;

    case 'Santé':
      return Icons.local_hospital;

    case 'Communication':
      return Icons.smartphone;

    case 'Autres':
    default:
      return Icons.category;
  }
}
