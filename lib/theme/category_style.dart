import 'package:flutter/material.dart';

import 'app_colors.dart';

// Les vues historiques utilisent categoryColor pour les libellés, pictogrammes
// et barres sur fond clair. Les pastels sont réservés aux fonds.
const _palette = <String, ({Color background, Color accent})>{
  'Alimentation': (background: Color(0xFFFFB99A), accent: Color(0xFFB44B1D)),
  'Transport': (background: Color(0xFFB5EAF5), accent: Color(0xFF0B738B)),
  'Études': (background: AppColors.lime, accent: Color(0xFF447531)),
  'Logement': (background: AppColors.ai, accent: Color(0xFF7753C4)),
  'Santé': (background: Color(0xFFF9BED1), accent: Color(0xFFBB3562)),
  'Loisirs': (background: Color(0xFFFCEB99), accent: Color(0xFF8E6600)),
  'Communication': (background: Color(0xFFC7E1FF), accent: Color(0xFF326DD1)),
};

/// Couleur du texte et des icônes posés directement sur un fond pastel.
const categoryForegroundColor = AppColors.ink;

Color categoryBackgroundColor(String name) =>
    _palette[name]?.background ?? AppColors.border;

/// Accent des pictogrammes et graphiques existants sur surface neutre.
Color categoryColor(String name) =>
    _palette[name]?.accent ?? const Color(0xFF707070);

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
