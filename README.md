# FinFloussi

Application Flutter de suivi des dépenses en dirhams marocains, conçue pour Android. Le profil invité fonctionne sans compte. L’interface propose le français, l’anglais et l’arabe.

Mini-projet 07 · ENIAD Berkane · Année universitaire 2026–2027

## Essayer la version de démonstration

Sur un appareil Android 7.0 ou plus récent, ouvrez l’APK fourni avec le projet et choisissez **Continuer sans compte**. Pour tester le suivi mensuel, fixez un budget de 3 000 MAD, ajoutez une dépense de 100 MAD et vérifiez que le solde passe à 2 900 MAD.

La version de démonstration ne peut pas lire les notifications des autres applications. La capture automatique Wallet est donc absente. Les rappels de factures restent disponibles si vous autorisez FinFloussi à envoyer ses propres notifications.

## Construire l’APK de démonstration sous Windows

Installez Flutter avec Dart `^3.13.7`, Android Studio, le SDK Android et un JDK 17. Dans PowerShell, depuis la racine du dépôt, exécutez les commandes suivantes.

```powershell
flutter doctor -v
flutter pub get
.\tools\build-local-release.ps1 -Submission
```

Le script produit **`build/app/outputs/flutter-apk/FinFloussi-Submission.apk`**. Il utilise une clé de test stockée dans le profil Windows. Partagez l’APK séparément du code source et gardez la clé privée. Pour une publication sur Google Play, suivez le [guide de signature](docs/release.md).

## Lancer la version de développement

Connectez un appareil Android ou lancez un émulateur. Le paquet Dart s’appelle `smart_expense_ai`. La version de développement inclut l’option [Wallet](docs/wallet_capture.md).

```powershell
flutter pub get
flutter devices
flutter run
```

Choisissez **Continuer sans compte**. Les fonctions locales ne nécessitent ni serveur ni clé API. Le [guide d’installation](docs/setup.md) détaille la configuration.

## Suivre un mois

Le [guide pratique](docs/guide.md) explique comment corriger une dépense, retrouver un achat et interpréter les statistiques. Pour changer de téléphone, consultez le [guide de récupération](docs/recovery.md) avant de désinstaller l’application.

1. Définissez le budget mensuel et, si nécessaire, les plafonds par catégorie. Activez la reconduction si vous souhaitez reprendre les limites au mois suivant.
2. Touchez **+** pour saisir une dépense. Vérifiez la date, le montant et la catégorie. La dictée et le [scan de reçu](docs/photo_expense.md) facilitent la saisie sur Android.
3. Ajoutez les échéances récurrentes. Pour un paiement déjà saisi, sélectionnez la dépense correspondante. Une liaison ne crée aucun mouvement supplémentaire.
4. Consultez le disponible après charges et les statistiques. Touchez une dépense récente pour la modifier. Le bouton de confidentialité masque les montants sur les onglets principaux.
5. Dans les paramètres de sauvegarde, enregistrez une copie privée hors du téléphone. Répétez l’opération après les changements importants.

## Comprendre les montants

Avec un budget de 3 000 MAD, 900 MAD de dépenses et 600 MAD de charges à payer, il reste 2 100 MAD sur le budget et **1 500 MAD disponibles après charges**. Une fois la charge enregistrée et rapprochée, les dépenses passent à 1 500 MAD et le disponible reste à 1 500 MAD.

Le [Coach](docs/coach.md) explique l’enveloppe du jour. Les projections restent des estimations. Une échéance ou une simulation de paiement ne déclenche aucun débit bancaire.

## Protéger et récupérer ses données

| Mode | Périmètre |
| --- | --- |
| Profil local | Données sur l’appareil. La désinstallation peut les effacer. |
| Fichier Android | Export manuel du profil actif. Restauration dans un profil invité vide. Fichier JSON non chiffré, 8 Mo maximum. |
| Compte Premium connecté | Synchronisation facultative des dépenses, budgets mensuels et règles. La fusion propage aussi les suppressions. |

Consultez le [guide de restauration](docs/recovery.md) avant de changer de téléphone. Le paiement simulé local ne donne aucun accès aux services distants.

## Documentation

- [Installation et options Android](docs/setup.md) · [Serveur et Premium](docs/cloud.md)
- [API Node.js](server/README.md) · [Déploiement sur Render](server/RENDER.md)
- [Architecture et stockage](docs/architecture.md) · [Interface et identité visuelle](docs/design.md)
- [Coach et calculs](docs/coach.md) · [Reçus et dictée](docs/photo_expense.md) · [Wallet](docs/wallet_capture.md)
- [Tests et scénarios de vérification](docs/tests.md) · [Publication Android](docs/release.md)

## Vérifier le projet

```powershell
flutter analyze --no-pub
flutter test --no-pub
npm --prefix server test
```

Les tests du serveur utilisent Node.js 24. Les essais de paiement sont des démonstrations. La publication demande une configuration de signature et des vérifications sur appareil.
