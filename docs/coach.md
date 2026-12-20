# Coach et calcul du disponible

## Trois montants à distinguer

- **Budget restant** = budget mensuel − dépenses enregistrées du mois.
- **Disponible après charges** = budget restant − charges encore à payer. Ce montant apparaît en premier pour le mois courant quand des charges sont en attente.
- **Enveloppe du jour** = montant disponible au début du jour, ramené au minimum à zéro, divisé par le nombre de jours restants, aujourd’hui compris. Les achats du jour diminuent ensuite le reste du jour.

Le 21 avril, il reste dix jours. Avec un budget de 3 000 MAD, 1 400 MAD dépensés avant aujourd’hui, 600 MAD de charges et 35 MAD dépensés aujourd’hui, l’enveloppe vaut 100 MAD. Il reste 65 MAD pour aujourd’hui, 1 565 MAD sur le budget et 965 MAD après charges.

Le calcul journalier ignore les achats futurs. La projection extrapole la moyenne depuis le début du mois. Sans historique, elle peut être absente. Les alertes comparent les montants en centimes aux seuils de 80 %, 90 %, 100 % et au dépassement.

## Paiements récurrents

Une échéance du 31 janvier tombe le dernier jour de février puis le 31 mars. Les retards restent réservés. Ignorer un mois ne crée aucune dépense.

- **Enregistrer** ajoute une dépense datée du jour, même si l’échéance est en retard.
- **Lier** utilise une dépense du même mois et du même montant. La catégorie ou le libellé normalisé doit correspondre. Un paiement manuel peut couvrir une seule échéance à la fois.
- Supprimer le paiement lié ou modifier son montant ou son mois rouvre l’échéance. Supprimer le plan conserve les dépenses.

Un échéancier actif prend le dessus sur une charge fixe de même nom normalisé. Pour les autres charges fixes, une dépense du mois de même libellé normalisé et de même montant compte une seule fois. Une charge peut aussi être cochée manuellement pour le mois.

## Accès en ligne

Les calculs sont locaux. Les questions libres demandent un compte Premium connecté et une activation explicite. Le serveur reçoit la question et un résumé du profil actif comprenant le budget, les dépenses agrégées, les catégories, les jours restants et la projection. Les charges fixes et le solde net restent locaux. Évitez les données personnelles dans les questions.

Voir la [configuration serveur](cloud.md). Les anciennes charges communes sans propriétaire restent hors du calcul. Vérifiez et ressaisissez celles qui vous concernent.
