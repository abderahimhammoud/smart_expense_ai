# Guide d'installation et de configuration — SmartExpense AI

## 1. Prérequis

Avant de lancer le projet, installer :

- Flutter SDK : version 3.47.8 (stable)
- Dart SDK : version 3.13.7
- Android Studio ou Visual Studio Code
- Un émulateur Android ou un téléphone Android
- Git

Vérifier les versions :

```bash
flutter --version
dart --version
```

Tous les membres de l'équipe doivent utiliser la même version de Flutter.

## 2. Récupération du projet

Cloner le dépôt :

```bash
git clone https://github.com/abderahimhammoud/smartexpense_ai.git
```

Accéder au dossier :

```bash
cd smartexpense_ai
```

Récupérer la dernière version de develop :

```bash
git checkout develop
git pull origin develop
```

## 3. Installation des dépendances

Exécuter :

```bash
flutter pub get
```

Cette commande télécharge les dépendances définies dans `pubspec.yaml`.

## 4. Préparation de l'émulateur Android

1. Ouvrir Android Studio.
2. Accéder à Device Manager.
3. Démarrer un émulateur Android.
4. Vérifier que Flutter détecte l'appareil :

```bash
flutter devices
```

Pour utiliser un téléphone physique :

1. Activer les options développeur.
2. Activer le débogage USB.
3. Connecter le téléphone à l'ordinateur.
4. Autoriser le débogage USB sur le téléphone.
5. Vérifier sa détection avec `flutter devices`.

## 5. Lancement de l'application

Dans le dossier du projet, exécuter :

```bash
flutter run
```

L'application SmartExpense AI devrait démarrer sur l'appareil sélectionné.

## 6. Vérification du projet

Analyser le code :

```bash
flutter analyze
```

Exécuter les tests :

```bash
flutter test
```

## 7. Génération de l'APK

Pour générer une version Android Release :

```bash
flutter build apk --release
```

Le fichier APK sera disponible dans :

```text
build/app/outputs/flutter-apk/app-release.apk
```

## 8. Dépannage

### Flutter n'est pas reconnu

Vérifier que Flutter est correctement installé et ajouté à la variable d'environnement PATH.

### Aucun appareil détecté

Exécuter :

```bash
flutter devices
```

Vérifier que l'émulateur est démarré ou que le débogage USB est activé.

### Problème de dépendances

Exécuter :

```bash
flutter clean
flutter pub get
```

Puis relancer :

```bash
flutter run
```

## 9. Données de démonstration

SmartExpense AI est un projet académique. Utiliser uniquement des données fictives pour les tests et les démonstrations. Ne pas saisir de véritables informations bancaires ou financières sensibles.

---

**SmartExpense AI — ENIAD Berkane**  
Projet académique — Mini-projet 07