[Local et Cloud Premium — configuration et démonstration](docs/cloud.md)

# SmartExpense AI

## Capture Wallet facultative sur Android

Sur Android, lancez `flutter run`, puis ouvrez
**Paramètres → Capture des paiements Wallet**. La capture reste désactivée
jusqu’à votre autorisation et votre activation. Les règles locales analysent
les paiements et proposent une vérification pour les devises étrangères,
les remboursements, les retraits et les doublons possibles. Utilisez uniquement
des données fictives pour les démonstrations. Consultez le
[guide de configuration et de confidentialité](docs/wallet_capture.md).

**Application mobile de gestion des dépenses personnelles avec catégorisation intelligente simulée**

Projet académique — Mini-projet 07  
ENIAD Berkane · Année universitaire 2026–2027

---

## 1. Présentation du projet

### Coach budgétaire (AI-30)

Sur Android, lancez `flutter run`, puis enregistrez le budget du mois dans **Paramètres**. Ajoutez vos charges fixes dans **Coach budgétaire**. Depuis le tableau de bord du mois en cours, ouvrez le coach pour simuler un achat, consulter vos conseils ou poser une question. Les calculs restent locaux. Pour les questions libres via OpenAI, consultez la [configuration du coach en ligne](docs/coach.md#online-coach). Le coach est disponible par défaut sur Android. [Calculs, règles et confidentialité](docs/coach.md).

### 1.1 Description

SmartExpense AI est une application mobile développée avec Flutter. Elle a pour objectif d'aider les étudiants à suivre leurs dépenses quotidiennes, à comprendre la répartition de leur budget et à identifier les principales catégories de dépenses.

L'application combine la gestion des dépenses, le suivi du budget, les statistiques et un système local de suggestion de catégories basé sur des règles.

### 1.2 Objectif

- Enregistrer et organiser les dépenses quotidiennes.
- Consulter le total des dépenses.
- Suivre le budget mensuel.
- Visualiser la répartition des dépenses par catégorie.
- Proposer automatiquement une catégorie à partir de la description d'une dépense.

### 1.3 Utilisateur cible

L'application est principalement destinée aux étudiants qui souhaitent suivre simplement leurs dépenses et mieux organiser leur budget personnel.

### 1.4 Captures d'écran

Les captures suivantes seront ajoutées après validation de l'interface finale.

| Écran | Capture |
|---|---|
| Liste des dépenses | `docs/screenshots/expenses.png` |
| Formulaire avec suggestion | `docs/screenshots/expense_form.png` |
| Résultat de catégorisation | `docs/screenshots/suggestion.png` |
| Alerte de budget | `docs/screenshots/budget_alert.png` |

---

## 2. Prérequis

Avant d'installer le projet, les outils suivants sont nécessaires :

| Outil | Version / Configuration |
|---|---|
| Flutter SDK | 3.47.8 (stable) |
| Dart SDK | 3.13.7 |
| Git | Installé et configuré |
| Android Studio | Avec Android SDK et Emulator |
| Visual Studio Code | Facultatif, avec extensions Flutter et Dart |
| Appareil Android | Émulateur ou téléphone physique |

**Important :** tous les membres de l'équipe doivent utiliser la même version de Flutter afin d'éviter les problèmes de compatibilité.

Pour vérifier les versions installées :

```bash
flutter --version
dart --version
```

Pour vérifier la configuration de l'environnement :

```bash
flutter doctor
```

Si les licences Android ne sont pas encore acceptées :

```bash
flutter doctor --android-licenses
```

---

## 3. Installation et lancement

### 3.1 Cloner le dépôt GitHub

Ouvrir un terminal et exécuter :

```bash
git clone https://github.com/abderahimhammoud/smartexpense_ai.git
```

Entrer dans le dossier du projet :

```bash
cd smartexpense_ai
```

### 3.2 Se placer sur la branche develop

```bash
git checkout develop
```

Récupérer les dernières modifications :

```bash
git pull origin develop
```

### 3.3 Installer les dépendances

```bash
flutter pub get
```

Cette commande télécharge les packages nécessaires au fonctionnement du projet.

### 3.4 Vérifier les appareils disponibles

```bash
flutter devices
```

Cette commande affiche les émulateurs et les appareils Android détectés.

### 3.5 Lancer l'application

Après avoir démarré un émulateur Android, exécuter :

```bash
flutter run
```

L'application devrait être compilée puis lancée sur l'appareil sélectionné.

---

## 4. Fonctionnalités du projet

L'application est organisée autour des fonctionnalités suivantes :

| Fonctionnalité | Description |
|---|---|
| Dashboard | Vue générale des dépenses et du budget |
| Gestion des dépenses | Consultation et organisation des dépenses |
| Formulaire | Saisie d'une dépense |
| Catégorisation | Suggestion locale d'une catégorie |
| Statistiques | Analyse des dépenses par catégorie |
| Paramètres | Configuration de l'application |

### Catégories de dépenses prévues

- Transport
- Alimentation
- Études
- Logement
- Loisirs
- Santé
- Communication
- Autres

Les fonctionnalités et les bonus seront documentés comme réalisés uniquement après leur implémentation et leur vérification.

---

## 5. Simulation IA — Catégorisation par règles

### 5.1 Principe

SmartExpense AI utilise un système de catégorisation locale basé sur des règles et des mots-clés.

**Il ne s'agit pas d'un modèle de Machine Learning entraîné.**

Le fonctionnement prévu est le suivant :

```text
Description de la dépense
          |
          v
Normalisation du texte
          |
          v
Recherche des mots-clés
          |
          v
Application des règles
          |
          v
Sélection de la meilleure correspondance
          |
          v
Catégorie suggérée
```

### 5.2 Entrée

L'utilisateur saisit une description de dépense.

Exemple :

```text
Taxi vers la faculté
```

### 5.3 Traitement

Le système :

1. Normalise la description.
2. Recherche les mots-clés correspondants.
3. Compare les règles disponibles.
4. Privilégie la correspondance la plus longue.
5. Prend en compte les règles définies par l'utilisateur.

### 5.4 Sortie

Le système retourne :

- La catégorie suggérée.
- Le mot-clé correspondant.
- L'information indiquant si la règle provient de l'utilisateur.

Exemple :

| Entrée | Mot-clé | Catégorie |
|---|---|---|
| Taxi vers la faculté | taxi | Transport |
| Restaurant universitaire | restaurant | Alimentation |
| Livre de programmation | livre | Études |

Si aucune règle ne correspond, la catégorie proposée par défaut est **Autres**.

### 5.5 Mention importante

Les suggestions sont des résultats illustratifs d'une **simulation locale par règles**.

Aucun modèle d'intelligence artificielle entraîné n'est utilisé dans cette version.

---

## 6. Structure du code

L'organisation actuelle du dossier `lib/` est la suivante :

```text
lib/
│
├── main.dart
│
├── models/
│   ├── app_category.dart
│   ├── budget.dart
│   ├── category_rule.dart
│   ├── classification_result.dart
│   └── expense.dart
│
└── screens/
    ├── dashboard_screen.dart
    ├── expenses_form_screen.dart
    ├── expenses_screen.dart
    ├── home_shell.dart
    ├── settings_screen.dart
    └── stats_screen.dart
```

### 6.1 Dossier models

Contient les modèles de données utilisés par l'application :

- `app_category.dart` : représentation des catégories.
- `budget.dart` : modèle du budget.
- `category_rule.dart` : modèle des règles de catégorisation.
- `classification_result.dart` : résultat de la catégorisation.
- `expense.dart` : modèle d'une dépense.

### 6.2 Dossier screens

Contient les différentes interfaces de l'application :

- `dashboard_screen.dart` : tableau de bord.
- `expenses_form_screen.dart` : formulaire d'ajout d'une dépense.
- `expenses_screen.dart` : liste des dépenses.
- `home_shell.dart` : structure principale et navigation.
- `settings_screen.dart` : paramètres.
- `stats_screen.dart` : statistiques.

### 6.3 Gestion d'état et navigation

Le projet utilise **Provider** comme solution de gestion d'état.

La navigation permet d'accéder aux différents écrans de l'application.

---

## 7. Tests

Les tests permettent de vérifier le comportement de l'application et la cohérence des calculs.

### 7.1 Exécuter les tests

À la racine du projet :

```bash
flutter test
```

### 7.2 Analyser le code

```bash
flutter analyze
```

### 7.3 Formater le code

```bash
dart format .
```

### 7.4 Cahier de tests

Le cahier de tests fonctionnels est destiné à couvrir notamment :

- La validation des montants.
- L'ajout et la modification des dépenses.
- La cohérence entre les totaux et les catégories.
- Le calcul du budget.
- La recherche et les filtres.
- La comparaison de périodes.
- La persistance des données.
- Les cas limites.

Les résultats des tests seront renseignés dans `docs/tests.md`.

**Remarque :** les tests doivent être réellement exécutés avant de déclarer leur statut comme réussi.

---

## 8. Répartition du travail

Le projet est réalisé par une équipe de quatre membres.

| Membre | Responsabilités |
|---|---|
| M1 | Gestion du projet et catégorisation intelligente simulée |
| M2 | Interface utilisateur, navigation et Dashboard |
| M3 | Gestion des dépenses, formulaires et listes |
| M4 | Statistiques, paramètres, tests et documentation |

Chaque membre travaille sur une branche dédiée à sa tâche. Les modifications sont ensuite proposées à l'équipe pour revue avant leur intégration dans `develop`.

---

## 9. Limites et perspectives

### 9.1 Limites

La version actuelle du projet présente les limites suivantes :

- Le système de catégorisation repose sur des règles locales et non sur un modèle entraîné.
- Aucune synchronisation cloud n'est prévue dans le périmètre initial.
- Les données utilisées sont des données fictives de démonstration.
- Les suggestions peuvent être incorrectes si la description ne correspond pas aux règles disponibles.

### 9.2 Perspectives

Les améliorations envisageables comprennent :

- L'intégration future d'un véritable modèle de Machine Learning.
- L'amélioration des règles de catégorisation.
- L'ajout de nouvelles statistiques.
- L'amélioration de l'expérience utilisateur.
- L'ajout de fonctionnalités d'exportation.

---

## 10. Exécution sur un téléphone Android

Il est également possible d'exécuter l'application sur un téléphone Android physique.

### Étape 1 — Activer les options développeur

Sur le téléphone :

1. Ouvrir les Paramètres.
2. Accéder à À propos du téléphone.
3. Appuyer plusieurs fois sur Numéro de build jusqu'à l'activation des options développeur.

### Étape 2 — Activer le débogage USB

1. Ouvrir les Options pour les développeurs.
2. Activer Débogage USB.
3. Connecter le téléphone à l'ordinateur avec un câble USB.
4. Accepter l'autorisation de débogage affichée sur le téléphone.

### Étape 3 — Vérifier la connexion

Dans le terminal :

```bash
flutter devices
```

Si le téléphone apparaît dans la liste, lancer :

```bash
flutter run
```

---

## 11. Génération de l'APK Android

Pour générer une version APK en mode release :

```bash
flutter build apk --release
```

Après la compilation, le fichier APK sera disponible ici :

```text
build/app/outputs/flutter-apk/app-release.apk
```

Cet APK peut être transféré vers un appareil Android pour installation et vérification.

Il est recommandé de tester également la version release avant la présentation finale.

---

## 12. Dépannage

### Problème : Flutter n'est pas reconnu

Vérifier que Flutter SDK est installé et que son dossier `bin` est ajouté à la variable d'environnement PATH.

### Problème : dépendances non installées

Exécuter :

```bash
flutter pub get
```

### Problème : aucun appareil détecté

Exécuter :

```bash
flutter devices
```

Vérifier que l'émulateur est démarré ou que le téléphone est connecté avec le débogage USB activé.

### Problème : licences Android

Exécuter :

```bash
flutter doctor --android-licenses
```

### Problème : erreurs de compilation

Exécuter les commandes suivantes :

```bash
flutter clean
flutter pub get
flutter analyze
flutter run
```

Si le problème persiste, vérifier la version Flutter et les messages d'erreur du terminal.

---

## 13. Sécurité et données de démonstration

SmartExpense AI est un projet académique de démonstration.

**Données fictives uniquement.**

L'application ne doit jamais demander de véritables identifiants bancaires ni de données financières sensibles.

Les utilisateurs doivent utiliser exclusivement des données fictives pour les essais et les démonstrations.

---

## Photo en dépense sur Android (AI-31)

Sur Android, lancez `flutter run` puis ouvrez **Dépenses → Scanner**. Photographiez un reçu, une étiquette ou choisissez une capture de paiement. La lecture ML Kit et les règles fonctionnent sur le téléphone. Vérifiez les champs proposés si le résultat est incertain, en devise étrangère ou susceptible de faire doublon. Pour un ajout automatique, **Annuler** et **Modifier** restent disponibles pendant dix secondes.

Avec un compte Premium connecté, activez **Scanner IA · Premium** avant de choisir la photo. **Envoyer et analyser avec l’IA** transmet l’image au serveur et à OpenAI. Vérifiez les articles, les montants et les doublons, puis enregistrez les lignes sélectionnées ensemble. Le scanner local reste disponible sans envoi de photo.

Dans **Paramètres → AI Labs → Photo en dépense**, réglez l’enregistrement automatique, les taux indicatifs et la conservation des photos (désactivée par défaut). Les quatre images fictives sont réservées au mode debug. [Fonctionnement, confidentialité et tests sur téléphone](docs/photo_expense.md).

## Technologies utilisées

- Flutter
- Dart
- Provider
- SharedPreferences
- fl_chart
- intl
- Git et GitHub

---

**SmartExpense AI — ENIAD Berkane**  
Mini-projet 07 · Année universitaire 2026–2027
