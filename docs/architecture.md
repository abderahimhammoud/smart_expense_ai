# SmartExpense AI — Architecture

## 1. Présentation

Ce document décrit l'architecture des modèles et des Providers utilisés dans SmartExpense AI.

L'application utilise Flutter et le package `provider` pour gérer l'état des données avec `ChangeNotifier`.

Les Providers permettent de partager les données entre les différents écrans de l'application.

## 2. Architecture des dossiers

```text
lib/
├── models/
│   ├── expense.dart
│   ├── budget.dart
│   ├── category_rule.dart
│   ├── classification_result.dart
│   └── app_category.dart
│
├── providers/
│   ├── expense_provider.dart
│   ├── budget_provider.dart
│   └── rules_provider.dart
│
├── screens/
├── services/
├── widgets/
├── utils/
├── theme/
└── main.dart

docs/
└── architecture.md
```

## 3. Modèles de données

### Expense

Représente une dépense dans l'application.

Champs :
- `id` : identifiant unique.
- `description` : description de la dépense.
- `amountMad` : montant en dirhams marocains.
- `date` : date de la dépense.
- `category` : catégorie de la dépense.

### Budget

Représente le budget mensuel.

Champs :
- `month` : mois au format `yyyy-MM`.
- `limitMad` : limite du budget en MAD.

### CategoryRule

Représente une règle de catégorisation.

Champs :
- `keyword` : mot-clé à reconnaître.
- `category` : catégorie associée.
- `isUser` : indique si la règle a été créée par l'utilisateur.

### ClassificationResult

Représente le résultat d'une classification.

Champs :
- `category` : 
- `matchedKeyword`
- `isUserRule`
- `isSimulation`
- `allMatches`

### AppCategory

Centralise les noms des catégories disponibles dans l'application.

## 4. Gestion de l'état : Providers

Les trois Providers héritent de `ChangeNotifier`.

Ils utilisent `notifyListeners()` pour notifier les écrans lorsqu'une donnée change.

### 4.1 ExpenseProvider

Fichier : `lib/providers/expense_provider.dart`

Responsabilité : gérer les dépenses en mémoire.

API publique :

```dart
List<Expense> get all;

ExpenseProvider({List<Expense>? initial});

void add(Expense expense);

void update(Expense expense);

void delete(String id);

void replaceAll(List<Expense> expenses);

List<Expense> expensesOfMonth(String monthKey);
```

La liste interne `_items` reste privée. Le getter `all` donne accès aux dépenses en lecture seule.

Les calculs de totaux et les filtres ne sont pas réalisés dans ce Provider.

### 4.2 BudgetProvider

Fichier : `lib/providers/budget_provider.dart`

Responsabilité : gérer les limites budgétaires mensuelles.

API publique :

```dart
double limitFor(String monthKey);

void setLimit(String monthKey, double value);
```

Si aucun budget n'est enregistré pour un mois, `limitFor()` retourne une limite par défaut de 1800 MAD.

La méthode `setLimit()` permet d'ajouter ou de modifier la limite d'un mois.

### 4.3 RulesProvider

Fichier : `lib/providers/rules_provider.dart`

Responsabilité : gérer les règles de catégorisation.

API publique :

```dart
List<CategoryRule> get rules;

bool addUserRule(CategoryRule rule);

void removeRule(CategoryRule rule);

void resetDefaults();
```

Les règles utilisateur sont placées avant les règles par défaut.

La liste des règles par défaut reste vide pour le moment. Elle sera complétée dans M1-05.

Dans M3, le formulaire insère `RememberRuleOption` lorsque la catégorie choisie
diffère de la suggestion. Le mot-clé proposé est le premier mot significatif
de la description, normalisé. À l'enregistrement, si l'option est cochée,
appeler `addUserRule(CategoryRule(keyword: keyword, category: category, isUser: true))`.

`addUserRule` refuse les mots-clés vides et ceux déjà présents pour la même
catégorie.

## 5. Enregistrement des Providers

Les trois Providers sont enregistrés dans `lib/main.dart` avec `MultiProvider`.

```dart
MultiProvider(
  providers: [
    ChangeNotifierProvider(
      create: (_) => ExpenseProvider(),
    ),
    ChangeNotifierProvider(
      create: (_) => BudgetProvider(),
    ),
    ChangeNotifierProvider(
      create: (_) => RulesProvider(),
    ),
  ],
  child: const MyApp(),
)
```

Ils sont ainsi accessibles depuis les écrans de l'application.

## 6. Utilisation dans les écrans

### Écouter les changements avec context.watch

Exemple : récupérer la liste des dépenses et actualiser l'écran lorsqu'elle change.

```dart
final expenses = context.watch<ExpenseProvider>().all;

Text('Nombre de dépenses : ${expenses.length}');
```

`context.watch` écoute les changements du Provider et reconstruit le widget lorsque celui-ci est notifié.

### Accéder au Provider avec context.read

Exemple : ajouter une dépense depuis un bouton.

```dart
context.read<ExpenseProvider>().add(expense);
```

`context.read` permet d'accéder au Provider sans écouter ses changements.

**Important :**
- Utiliser `context.watch` dans la méthode `build`.
- Utiliser `context.read` dans les callbacks comme `onPressed`.

## 7. Répartition des responsabilités

| Composant | Responsabilité |
|---|---|
| Models | Représenter les données |
| ExpenseProvider | Gérer les dépenses |
| BudgetProvider | Gérer les limites budgétaires |
| RulesProvider | Gérer les règles de catégorisation |
| StatsService | Calculer les statistiques et les totaux |
| expense_filters.dart | Filtrer et trier les dépenses |

Les calculs de totaux sont réalisés dans `StatsService` (M4-03), et les filtres dans `lib/utils/expense_filters.dart` (M3).

## 8. Évolutions prévues

- M1-05 : ajouter le dictionnaire de règles par défaut.
- M1-10 : intégrer la persistance locale avec `StorageService`.
- M1-11 : ajouter les calculs métier du budget.
- M4-03 : développer `StatsService`.

---

**Projet :** SmartExpense AI  
**Équipe :** ENIAD Berkane — Mini-projet 07  
**Responsable :** Abderahim Hammoud
