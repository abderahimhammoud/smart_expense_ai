# Architecture de FinFloussi

`lib/main.dart` construit les services avec Provider. `AuthDataSync` charge les dépenses, budgets, règles et réglages du Coach pour le profil actif. Wallet change de profil après le chargement du journal. Le scanner tente ensuite de récupérer les opérations interrompues.

`lib/routes.dart` distribue les écrans. `HomeShell` conserve les onglets. La route de saisie accepte une dépense existante, une date, un brouillon Wallet ou un reçu. En mode brouillon, la validation renvoie la dépense au module appelant pour enregistrement.

| Couche | Responsabilité |
| --- | --- |
| `lib/screens`, `lib/widgets`, `lib/theme` | Navigation, formulaires et identité visuelle |
| `lib/providers` | État du profil, journal, budgets, règles et échéances |
| `lib/services` | Calculs, classification, synchronisation et sauvegarde |
| `lib/database`, `lib/repositories` | Schéma SQLite, migrations et suivi des changements |
| `lib/coach`, `lib/photo_expense`, `lib/wallet_capture` | Outils facultatifs |
| `android/app/src/main/kotlin` | Documents, dictée, rappels et notifications |
| `server` | Serveur Node.js, base des comptes et appels distants |

## Stockage local

La base `smart_expense_ai.db` utilise le schéma 7 avec clés étrangères. Le profil invité porte l’identifiant `local`. Les copies de comptes distants utilisent le préfixe `cloud:`.

- `expenses`, `budgets` et `category_rules` alimentent la synchronisation. Les deux premières tables conservent les montants en MAD. Les comparaisons de budget et les agrégations statistiques utilisent les centimes.
- `category_limits` et `savings_goals` stockent les montants en centimes. `budget_renewal` mémorise le dernier mois de reconduction.
- `financial_settings` contient les échéanciers et réglages du Coach par profil. `PlanStorage` reprend les anciennes préférences déjà rattachées au profil. La suppression de l’utilisateur entraîne la suppression de ces lignes.
- Langue et thème restent sur l’appareil. Wallet conserve séparément les événements traités et la file Android. Les anciennes clés communes sans propriétaire identifiable ne sont pas attribuées automatiquement.

Le [fichier de récupération](recovery.md) lit les sept tables financières dans une transaction. Les colonnes sont définies dans `lib/services/ledger_backup.dart`. Le transfert exclut les tables de comptes et de synchronisation. Le sélecteur de documents utilise le canal `finfloussi/backup`.

La [synchronisation](cloud.md) exige un compte Premium connecté et un consentement. Une pause de synchronisation laisse les outils distants du Coach, de la voix et du scanner disponibles.
