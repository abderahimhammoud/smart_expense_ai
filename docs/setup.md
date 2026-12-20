# Installer FinFloussi

## Environnement Android

- Flutter sur le canal stable avec Dart compatible avec la contrainte de `pubspec.yaml` (actuellement `^3.13.7`).
- Android Studio, Android SDK, outils en ligne de commande, ADB et JDK 17.
- Un téléphone avec débogage USB autorisé ou un émulateur. Utilisez un vrai téléphone pour les essais micro, caméra, fichiers et notifications.
- Node.js 24 uniquement pour le serveur facultatif et ses tests. Le mode Wi-Fi local utilise aussi OpenSSL.

À la racine du dépôt, exécutez les commandes suivantes.

```powershell
flutter --version
flutter doctor -v
flutter pub get
flutter devices
flutter run
```

Si plusieurs appareils apparaissent, utilisez `flutter run -d IDENTIFIANT`. Ouvrez un profil invité et testez une saisie manuelle avant de configurer le réseau.

## Options de compilation

| Option | Effet |
| --- | --- |
| `--dart-define=COACH=false` | Retire le Coach activé par défaut sur Android |
| `--dart-define=COACH_ONLINE=false` | Désactive les questions distantes du Coach |
| `--dart-define=PHOTO_EXPENSE=false` | Retire les contrôles du scanner |
| `--dart-define=WALLET_CAPTURE=false` | Désactive la capture Wallet et son service |
| `--dart-define=COACH_URL=https://votre-domaine.example/coach` | Désigne le serveur des fonctions connectées |

Relancez une compilation complète après un changement de configuration native. Gardez les clés API sur le serveur. Suivez le [guide réseau](cloud.md) pour choisir entre USB, Wi-Fi et serveur HTTPS.

## Construire et tester

```powershell
flutter build apk --debug --no-pub
```

L’APK de développement se trouve dans `build/app/outputs/flutter-apk/app-debug.apk`. Exportez le journal avant toute désinstallation ou changement de signature. Consultez les [tests](tests.md), le [guide de récupération](recovery.md) et les [conditions de publication](release.md).
