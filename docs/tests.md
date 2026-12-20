# Vérifier FinFloussi

## Tests reproductibles

Après `flutter pub get`, exécutez depuis la racine du dépôt avec Flutter et Node.js 24.

```powershell
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
node --test server/cloud.test.mjs server/coach.test.mjs server/receipt.test.mjs server/voice.test.mjs
flutter build apk --debug --no-pub
```

Pour cibler les calculs, les échéances et les migrations, utilisez cette commande.

```powershell
flutter test --no-pub test/ledger_backup_test.dart test/recurring_test.dart test/coach/allowance_test.dart test/database_helper_test.dart
```

Les tests utilisent des données fictives. Les essais sur un vrai téléphone restent nécessaires pour les sélecteurs de fichiers, les permissions, les notifications, la reconnaissance vocale et la caméra.

## Scénarios d’acceptation Android

| Action | Résultat attendu |
| --- | --- |
| Saisir 0,10 puis 0,20 MAD avec une limite de 0,30 MAD | Limite atteinte, solde nul, aucun dépassement |
| Saisir le [cas du 21 avril](coach.md) | Enveloppe de 100 MAD, reste du jour de 65 MAD |
| Saisir le montant d’une échéance puis choisir de la lier | Une seule dépense, réserve libérée. Supprimer cette dépense rouvre l’échéance |
| Refuser le rapprochement puis ouvrir le paiement récurrent | Choix entre une dépense existante et un nouvel enregistrement |
| Passer au mois précédent, toucher **+** et choisir un jour | Date reprise par le formulaire. Vérifier le mois dans **Voir tout** |
| Corriger la date d’un scan et annuler une modification | Journal inchangé après annulation |
| Masquer les montants puis redémarrer | Confidentialité conservée sur les onglets principaux du profil |
| Passer du profil A à B puis revenir à A | Vérifier dépenses, objectifs, charges, alertes, événements et file Wallet séparément |
| Exporter puis restaurer sur un profil invité vide | Vérifier les sept tables, la reconduction, les liens, les totaux et les rappels désactivés |
| Refuser une restauration, importer un fichier modifié ou viser un profil occupé | Aucun remplacement, aucune insertion partielle |
| Simuler Premium en invité | Aucun débit ni compte créé. Aucun droit serveur |
| Activer puis suspendre la synchronisation | Vérifier le dernier succès et la conservation de la copie en ligne |
| Tester le français, l’anglais et l’arabe sur petit écran | Actions accessibles avec texte agrandi, thème sombre et clavier ouvert |

Consultez aussi les [vérifications de publication](release.md).

