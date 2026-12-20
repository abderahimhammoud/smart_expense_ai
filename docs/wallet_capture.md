# Capture des paiements Wallet sur Android

## Activation

Ouvrez les paramètres Wallet, consultez les autorisations demandées, autorisez l’accès aux notifications dans Android et choisissez les applications à surveiller. Activez la capture pour le profil concerné. Le réglage `--dart-define=WALLET_CAPTURE=false` désactive cette fonction à la compilation.

L’autorisation Android concerne l’application entière. La sélection des sources, la pause, les taux et l’historique sont associés au profil. L’accès aux notifications est sensible. Limitez les sources et révoquez l’autorisation dans Android si vous cessez d’utiliser la fonction.

## Traitement

Le service Android conserve temporairement les notifications retenues. Les règles locales reconnaissent les montants et marchands. Contrôlez les devises, les remboursements, les retraits et les doublons possibles. Vérifiez les taux avant une conversion. Les montants très proches à moins de dix minutes d’écart peuvent signaler un doublon. Les remboursements et retraits ne sont jamais ajoutés automatiquement. Accepter un remboursement crée une dépense positive. Refusez-le si cela fausse le total. Avec l’ajout automatique, vérifiez le journal avant de ressaisir un paiement.

La file native est limitée à 500 notifications et purgée lors des accès après sept jours. L’historique traité est limité à 500 événements et purgé après 30 jours lors du traitement. La clé locale est `wallet_capture_v1:<profil>`. La file Android est sélectionnée par profil. L’ancienne file commune et les historiques sans propriétaire ne sont pas importés automatiquement.

Les dépenses enregistrées suivent les règles normales de [sauvegarde](recovery.md). Les notifications, taux et historiques de capture restent hors du fichier et de la synchronisation.

## Essais

Utilisez des données fictives. Testez l’autorisation refusée, la pause, la reprise, le changement de profil et le retour au profil initial. Contrôlez aussi deux notifications identiques, une devise étrangère et une notification provenant d’une source exclue. Vérifiez que la dépense n’est enregistrée qu’une fois.
