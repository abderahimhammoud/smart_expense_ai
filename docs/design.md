# SmartExpense AI — Charte graphique

- Auteur : Mohamed Hassani (M2)
- Module : Développement mobile multiplateforme
- Tâche : M2-01 — Charte graphique & thème
- Framework : Flutter — Material Design 3
- Version : 1.0

## 1. Objectif

Garantir une identité visuelle cohérente sur tous les
écrans de SmartExpense AI et faciliter la réutilisation
des composants graphiques par les membres de l'équipe.

## 2. Palette de couleurs

| Couleur | Code HEX | Utilisation |
|---|---|---|
| Principale | #0F766E | Navigation et actions principales |
| Secondaire | #2563EB | Actions secondaires |
| Arrière-plan | #F4F7FB | Fond des écrans |
| Succès | #059669 | Budget respecté |
| Avertissement | #D97706 | Budget presque atteint |
| Erreur | #DC2626 | Dépassement du budget |

## 3. Couleurs et icônes des catégories

| Catégorie | Couleur | Icône Flutter |
|---|---|---|
| Transport | #2563EB | directions_bus |
| Alimentation | #EA580C | restaurant |
| Études | #7C3AED | school |
| Logement | #0F766E | home |
| Loisirs | #DB2777 | sports_esports |
| Santé | #DC2626 | local_hospital |
| Communication | #0891B2 | smartphone |
| Autres | #64748B | category |

## 4. Typographie

Utilisation de la typographie native de Flutter
avec Material Design 3.

- Titres : textTheme.titleLarge
- Sous-titres : textTheme.titleMedium
- Texte principal : textTheme.bodyMedium
- Informations secondaires : textTheme.bodySmall

Les styles doivent être récupérés à partir du thème.

## 5. Espacements

| Constante | Valeur | Utilisation |
|---|---|---|
| kSpace8 | 8 | Petit espacement |
| kSpace16 | 16 | Espacement standard |
| kSpace24 | 24 | Espacement entre sections |

Rayon de bordure des boutons et champs : 12 pixels logiques.

## 6. Utilisation du thème

```dart
import 'package:smart_expense_ai/theme/app_theme.dart';
```

Dans MaterialApp :

```dart
theme: AppTheme.light,
```

L'intégration dans main.dart est réalisée par M1.

## 7. Utilisation des catégories

```dart
import 'package:smart_expense_ai/theme/category_style.dart';
```

```dart
categoryColor('Transport');
categoryIcon('Transport');
```

## 8. Formatage des données

```dart
import 'package:smart_expense_ai/utils/formatters.dart';
```

| Fonction | Exemple | Résultat |
|---|---|---|
| formatMad | formatMad(25) | 25,00 MAD |
| formatDate | formatDate(DateTime(2026, 11, 3)) | 03/11/2026 |
| monthKey | monthKey(DateTime(2026, 11, 3)) | 2026-11 |
| monthLabel | monthLabel('2026-11') | novembre 2026 |

## 9. Règles graphiques communes

- Réutiliser les couleurs et les espacements définis.
- Utiliser les fonctions communes de formatage.
- Respecter les huit catégories officielles.
- Afficher les textes de l'interface en français.
- Ne pas utiliser uniquement la couleur pour signaler
  une erreur ou une alerte.
- Adapter les interfaces aux différentes tailles d'écran.
- Éviter la duplication du code graphique.

## 10. Tests unitaires

Le fichier test/formatters_test.dart contient 12 tests
unitaires couvrant les quatre fonctions de formatage.

Commande d'exécution :

```bash
flutter test test/formatters_test.dart
```