# Sauvegarder et restaurer FinFloussi

## Avant de changer de téléphone

1. Ouvrez le profil à conserver et vérifiez le dernier mois saisi.
2. Dans **Paramètres → Sauvegarde et confidentialité**, choisissez **Enregistrer une sauvegarde**. Android vous demande où enregistrer le fichier JSON.
3. Conservez une copie dans un emplacement privé accessible depuis un autre appareil. Le fichier contient des données financières lisibles en clair. Si vous choisissez un fournisseur distant, ce fournisseur reçoit le fichier.
4. Vérifiez que le fichier existe et gardez votre ancienne copie jusqu’au contrôle de la restauration. Répétez ces étapes pour chaque profil.

L’export est manuel. Il n’y a ni envoi automatique du fichier ni restauration Android automatique. Sans fichier ni synchronisation antérieure, une perte du téléphone peut être définitive.

## Restaurer une copie

Sur le téléphone de destination, choisissez **Continuer sans compte**. Avant toute saisie, ouvrez les mêmes paramètres, choisissez **Restaurer le fichier**, puis sélectionnez votre propre copie. Vérifiez les nombres de dépenses, budgets, règles, plafonds et objectifs avant de confirmer.

La restauration exige un profil invité vide. Elle refuse de remplacer un historique existant. En cas de refus, conservez les deux jeux de données. Utilisez une installation distincte et vide pour consulter la copie. Aucun rapprochement automatique de deux fichiers n’est prévu.

Vérifiez les totaux mensuels, les objectifs et les échéances après restauration. Réactivez les rappels si nécessaire. La reconduction automatique du budget peut créer le budget du mois courant au chargement.

| Données | Fichier | Synchronisation Premium |
| --- | --- | --- |
| Dépenses, budgets mensuels, règles personnelles | Oui | Oui |
| Plafonds, reconduction, objectifs et sommes épargnées | Oui | Non |
| Échéances, mois ignorés, paiements liés | Oui | Non |
| Charges fixes du Coach et suivi des paiements | Oui | Non |
| Photos, audio, historique Wallet, autorisations, préférences et accès au compte | Non | Non |

Une dépense enregistrée depuis un reçu ou Wallet fait partie du journal. Le document source et la notification restent exclus.

## Si la restauration échoue

- Annuler le sélecteur ou la confirmation laisse le journal inchangé.
- Vérifiez la taille du fichier (8 Mo maximum), sa provenance et le profil actif. Une copie tronquée, modifiée ou d’une version incompatible peut être refusée. Essayez la dernière copie intacte.
- Si le fichier a été importé mais que l’écran ne s’est pas actualisé, rouvrez l’application et contrôlez le journal.
- Pour retrouver la copie en ligne, connectez-vous au même compte Premium et autorisez la synchronisation. Consultez la dernière synchronisation réussie. Les données locales en attente restent sur leur appareil d’origine.

## Format

L’enveloppe `FinFloussi/1` contient une chaîne JSON et son empreinte SHA-256. Cette vérification détecte les corruptions accidentelles. Elle ne prouve pas l’origine du fichier. Le lecteur contrôle les tables, les champs et les types attendus. Les insertions partagent une transaction SQLite et le profil actif est revérifié avant validation. Aucun identifiant de compte ni jeton de connexion n’est nécessaire pour restaurer.
