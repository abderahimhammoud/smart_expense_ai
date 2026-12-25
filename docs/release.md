# FinFloussi — publication Android

## APK de démonstration sans accès aux notifications des autres applications

Sous Windows, après `flutter pub get`, exécutez `.\tools\build-local-release.ps1 -Submission`.
Le fichier `build/app/outputs/flutter-apk/FinFloussi-Submission.apk` utilise la clé de test locale.
Cette variante désactive la capture Wallet et retire le service d’écoute du manifeste Android.
Les rappels de factures restent disponibles.

## Préparer le paquet

Le paquet de développement conserve l’identifiant `com.example.smart_expense_ai`. Gradle vérifie les paramètres ci-dessous avant de compiler une version de publication. Les valeurs sont fournies uniquement à l’environnement de compilation, par exemple par un gestionnaire de secrets de CI. Ne placez ni mots de passe ni clés dans le dépôt ou dans les paramètres Dart.

| Variable | Valeur attendue |
| --- | --- |
| `FINFLOUSSI_APPLICATION_ID` | Identifiant Android définitif choisi par le propriétaire, identique à celui de la fiche de publication |
| `FINFLOUSSI_STORE_FILE` | Chemin absolu du fichier de signature hors du dépôt |
| `FINFLOUSSI_STORE_PASSWORD` | Mot de passe du fichier |
| `FINFLOUSSI_KEY_ALIAS` | Alias de la clé d’envoi dédiée |
| `FINFLOUSSI_KEY_PASSWORD` | Mot de passe de la clé |

Vérifiez que la version et le numéro de compilation dans `pubspec.yaml` correspondent à la publication prévue. Le contrôle de configuration ne vérifie pas à lui seul la validité des mots de passe ou l’identité du certificat. Comparez le certificat du paquet final au certificat d’envoi attendu.

## Vérifications avant publication

Depuis la racine du projet, avec le SDK Flutter et Node installés, exécutez les commandes suivantes. Arrêtez la publication si une étape échoue.

```powershell
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
npm --prefix server test
flutter build appbundle --release --no-pub
```

La compilation Flutter déclenche automatiquement la tâche Gradle `checkFinFloussiRelease` avant `preReleaseBuild`. Si elle échoue, vérifiez les cinq variables de signature et retirez les certificats LAN ou secrets des paramètres Dart. Le script Gradle Windows peut être absent d’un dépôt fraîchement cloné.

Sur Android, la version standard utilise `https://finfloussi-api.onrender.com/coach`. Pour changer de serveur, ajoutez `--dart-define=COACH_URL=https://votre-domaine/coach` avec le domaine réel et un certificat de confiance. Pour une version release hors ligne, utilisez `--dart-define=COACH_URL=`. Validez aussi les routes de compte sur ce même hôte. Gardez la clé OpenAI sur le serveur. Les certificats LAN sont réservés aux tests. N’activez pas `--demo-payments` sur le serveur public.

Le paiement local de démonstration reste accessible sans inscription et ne donne pas de jeton serveur. Il n’y a aucun encaissement réel. Le serveur de démonstration et sa base de comptes doivent rester séparés du service public.

## Tester une version optimisée sous Windows

Après `flutter pub get`, exécutez `.\tools\build-local-release.ps1` depuis la racine. Le script utilise `JAVA_HOME` ou le JDK intégré à Android Studio. Il crée une clé de test et protège son mot de passe avec le compte Windows dans `%LOCALAPPDATA%\FinFloussi\localtest`. Il rétablit les variables de signature en quittant.

Sans `-Submission`, le script produit `build/app/outputs/flutter-apk/FinFloussi-localtest.apk` avec l’option Wallet. Les deux variantes de test utilisent le même identifiant `com.finfloussi.localtest` et la même clé sur ce poste. Installer l’une remplace l’autre. La version de développement peut coexister avec elles et conserve ses propres données. Pour publier, reconstruisez le paquet avec les paramètres de publication ci-dessus.

Vérifiez la lecture d’un reçu en mode avion sur cette version. Le scanner local utilise le modèle latin. Les règles de `android/app/proguard-rules.pro` ignorent les avertissements liés aux modèles facultatifs absents. Si vous activez un autre modèle, ajoutez sa dépendance et retirez les règles correspondantes.

Le paquet de publication est attendu dans `build/app/outputs/bundle/release/app-release.aab`. Pour les essais locaux sans signature de publication, utilisez `flutter build apk --debug --no-pub`. Ne distribuez pas cet APK comme version de production.

## Essais sur téléphone

Utilisez des profils et des reçus fictifs. Notez la version Android, la version de l’application et le résultat de chaque essai.

- [ ] Installer puis mettre à jour une version avec le même identifiant et la même signature. Vérifier dépenses, plafonds, objectifs et échéances après redémarrage.
- [ ] Ouvrir un profil hors ligne, saisir une dépense, modifier sa date, la supprimer puis annuler. Vérifier les totaux après redémarrage.
- [ ] Refuser puis autoriser le micro et les notifications. Vérifier les rappels après redémarrage du téléphone et changement de fuseau horaire, sans montant ni nom de facture visible.
- [ ] Contrôler le scan, la dictée et les suggestions en français, anglais et arabe, avec texte agrandi et thème sombre.
- [ ] Tester la connexion au serveur prévu, le refus de synchronisation, l’activation explicite et la restauration. Vérifier qu’un compte gratuit ne peut pas utiliser les services Premium en ligne.
- [ ] Déconnecter le profil A en conservant la copie, passer à B, puis revenir à A. Refaire le test en supprimant la copie de A. Vérifier les photos, les échéances, les préférences et les données du profil B.
- [ ] Vérifier la politique de sauvegarde Android et les déclarations de confidentialité avant diffusion. Les données locales sont exclues des sauvegardes et transferts Android. La synchronisation du compte couvre uniquement dépenses, budgets et règles. Les objectifs, plafonds, photos et échéances restent locaux. Prévenir les utilisateurs avant désinstallation.
- [ ] Vérifier que les charges du Coach, les événements Wallet et la file de notifications changent avec le profil. Supprimer une copie locale et contrôler que le second profil reste intact.
- [ ] Tester un [export et une restauration](recovery.md) sur deux installations Android. Contrôler les montants et les échéances, le refus d’un profil occupé et l’avertissement sur le fichier non chiffré.
- [ ] Vérifier la mise à niveau depuis le schéma 6. Informer les utilisateurs que les anciens réglages communs sans propriétaire ne sont pas repris automatiquement.
- [ ] Vérifier sur le paquet signé les permissions, l’identifiant, la version et l’absence de reçus de démonstration. Si Wallet est désactivé, compiler avec `--dart-define=WALLET_CAPTURE=false` et contrôler que le service est désactivé.
