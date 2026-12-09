import 'package:flutter/material.dart';

// Importation du thème et des styles de l'application.
import '../theme/app_theme.dart';
import '../theme/category_style.dart';

// Importation des fonctions de formatage.
import '../utils/formatters.dart';

// Importation des widgets réutilisables créés par M2.
import '../widgets/empty_state.dart';
import '../widgets/section_header.dart';
import '../widgets/summary_card.dart';

/// Écran des statistiques.
///
/// Cette version utilise des données fictives pour la maquette M4-04.
/// Aucune connexion à la base de données ou au Provider n'est nécessaire.
class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  // ------------------------------------------------------------
  // 1. DONNÉES FICTIVES
  // ------------------------------------------------------------

  /// Liste des dépenses fictives réparties par catégorie.
  ///
  /// Chaque élément contient :
  /// - Le nom de la catégorie.
  /// - Le montant dépensé en MAD.
  /// - Le pourcentage du total général.
  static const List<_CategoryStat> _categories = [
    _CategoryStat('Transport', 800, 20),
    _CategoryStat('Alimentation', 1200, 30),
    _CategoryStat('Études', 400, 10),
    _CategoryStat('Logement', 800, 20),
    _CategoryStat('Loisirs', 300, 7.5),
    _CategoryStat('Santé', 200, 5),
    _CategoryStat('Communication', 200, 5),
    _CategoryStat('Autres', 100, 2.5),
  ];

  /// Total général des dépenses fictives.
  static const double _total = 4000;

  /// Données fictives pour comparer deux périodes.
  ///
  /// Chaque catégorie contient :
  /// - Le montant de la période précédente.
  /// - Le montant de la période actuelle.
  static const List<_ComparisonStat> _comparisons = [
    _ComparisonStat('Alimentation', 1000, 1200),
    _ComparisonStat('Transport', 700, 800),
    _ComparisonStat('Logement', 800, 800),
    _ComparisonStat('Loisirs', 400, 300),
  ];

  // ------------------------------------------------------------
  // 2. CONSTRUCTION DE L'ÉCRAN
  // ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // Récupération du thème actuel de l'application.
    final theme = Theme.of(context);

    return Scaffold(
      // Barre supérieure de l'écran.
      appBar: AppBar(title: const Text('Statistiques')),

      // Contenu principal avec défilement vertical.
      body: ListView(
        padding: const EdgeInsets.all(kSpace16),
        children: [
          // Section : vue générale.
          const SectionHeader('Vue générale'),

          // Carte affichant le total de toutes les dépenses.
          SummaryCard(
            title: 'Total général',
            value: formatMad(_total),
            icon: Icons.account_balance_wallet,
            color: AppTheme.primaryColor,
          ),

          // Section : répartition des dépenses par catégorie.
          const SectionHeader('Dépenses par catégorie'),

          // Affichage d'un message si aucune catégorie n'est disponible.
          if (_categories.isEmpty)
            const EmptyState(
              icon: Icons.bar_chart,
              message: 'Aucune dépense disponible pour le moment.',
            )
          else
            // Affichage d'une carte pour chaque catégorie.
            ..._categories.map((category) => _CategoryCard(category: category)),

          // Section : comparaison entre deux périodes.
          const SectionHeader('Comparaison'),

          // Carte contenant les informations de comparaison.
          Card(
            child: Padding(
              padding: const EdgeInsets.all(kSpace16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Titre de la comparaison.
                  Text(
                    'Mois précédent vs mois actuel',
                    style: theme.textTheme.titleMedium,
                  ),

                  const SizedBox(height: kSpace8),

                  // Description de la comparaison.
                  Text(
                    'Comparaison des dépenses par catégorie',
                    style: theme.textTheme.bodySmall,
                  ),

                  const SizedBox(height: kSpace16),

                  // Affichage des résultats pour chaque catégorie.
                  ..._comparisons.map(
                    (comparison) => _ComparisonTile(comparison: comparison),
                  ),
                ],
              ),
            ),
          ),

          // Espacement à la fin de la liste.
          const SizedBox(height: kSpace24),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------
// 3. MODÈLE DES STATISTIQUES PAR CATÉGORIE
// ------------------------------------------------------------

/// Représente les statistiques d'une seule catégorie.
///
/// Ce modèle contient uniquement les données nécessaires
/// à l'affichage de la maquette.
class _CategoryStat {
  final String name;
  final double amount;
  final double percentage;

  const _CategoryStat(this.name, this.amount, this.percentage);
}

// ------------------------------------------------------------
// 4. WIDGET D'AFFICHAGE D'UNE CATÉGORIE
// ------------------------------------------------------------

/// Affiche une catégorie avec son montant et sa barre de progression.
class _CategoryCard extends StatelessWidget {
  final _CategoryStat category;

  const _CategoryCard({required this.category});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Récupération de la couleur officielle de la catégorie.
    final color = categoryColor(category.name);

    return Card(
      margin: const EdgeInsets.only(bottom: kSpace8),
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Première ligne : icône, nom et montant.
            Row(
              children: [
                // Icône associée à la catégorie.
                Icon(categoryIcon(category.name), color: color),

                const SizedBox(width: kSpace8),

                // Nom de la catégorie.
                Expanded(
                  child: Text(
                    category.name,
                    style: theme.textTheme.titleMedium,
                  ),
                ),

                // Montant dépensé dans cette catégorie.
                Text(
                  formatMad(category.amount),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            const SizedBox(height: kSpace16),

            // Deuxième ligne : barre de progression et pourcentage.
            Row(
              children: [
                // Barre représentant le pourcentage des dépenses.
                Expanded(
                  child: LinearProgressIndicator(
                    value: category.percentage / 100,
                    minHeight: 8,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    color: color,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),

                const SizedBox(width: kSpace16),

                // Pourcentage des dépenses de cette catégorie.
                Text(
                  '${category.percentage.toStringAsFixed(1).replaceAll('.', ',')}%',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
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

// ------------------------------------------------------------
// 5. MODÈLE DE COMPARAISON
// ------------------------------------------------------------

/// Représente les données de comparaison d'une catégorie.
///
/// previousAmount : montant de la période précédente.
/// currentAmount  : montant de la période actuelle.
class _ComparisonStat {
  final String category;
  final double previousAmount;
  final double currentAmount;

  const _ComparisonStat(this.category, this.previousAmount, this.currentAmount);
}

// ------------------------------------------------------------
// 6. WIDGET D'AFFICHAGE DE LA COMPARAISON
// ------------------------------------------------------------

/// Affiche l'évolution des dépenses d'une catégorie.
class _ComparisonTile extends StatelessWidget {
  final _ComparisonStat comparison;

  const _ComparisonTile({required this.comparison});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Calcul de la différence entre les deux périodes.
    final difference = comparison.currentAmount - comparison.previousAmount;

    // Détermination de l'évolution des dépenses.
    final isIncrease = difference > 0;
    final isDecrease = difference < 0;

    // Couleur selon l'évolution :
    // Rouge : augmentation des dépenses.
    // Vert  : diminution des dépenses.
    // Gris  : aucune variation.
    final color = isIncrease
        ? AppTheme.errorColor
        : isDecrease
        ? AppTheme.successColor
        : Colors.grey;

    // Icône correspondant à l'évolution.
    final icon = isIncrease
        ? Icons.trending_up
        : isDecrease
        ? Icons.trending_down
        : Icons.trending_flat;

    // Texte décrivant l'évolution.
    final status = isIncrease
        ? 'Hausse'
        : isDecrease
        ? 'Baisse'
        : 'Stable';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: kSpace8),
      child: Column(
        children: [
          // Première ligne : catégorie et montant actuel.
          Row(
            children: [
              Expanded(
                child: Text(
                  comparison.category,
                  style: theme.textTheme.titleSmall,
                ),
              ),

              // Montant de la période actuelle.
              Text(
                formatMad(comparison.currentAmount),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          const SizedBox(height: kSpace8),

          // Deuxième ligne : ancien montant et évolution.
          Row(
            children: [
              // Montant de la période précédente.
              Expanded(
                child: Text(
                  'Précédent : ${formatMad(comparison.previousAmount)}',
                  style: theme.textTheme.bodySmall,
                ),
              ),

              // Icône indiquant la tendance.
              Icon(icon, color: color, size: 18),

              const SizedBox(width: kSpace8),

              // Montant de la différence entre les périodes.
              Text(
                '$status : ${formatMad(difference.abs())}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          // Séparateur entre les catégories.
          const Divider(height: kSpace24),
        ],
      ),
    );
  }
}
