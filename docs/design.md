# Interface de FinFloussi

Le fichier `assets/finfloussi_icon.png` est la source du logo transparent. Conservez ses proportions et contrôlez les icônes Android après chaque remplacement.

La palette de `lib/theme/app_colors.dart` utilise le fond clair `#F4F4F2`, l’encre `#202020` et le vert clair `#C6F69B`. Les styles communs se trouvent dans `lib/theme/app_theme.dart`. Utilisez les couleurs du thème pour le texte et les erreurs.

## Parcours à préserver

1. Le tableau de bord affiche le mois et le montant principal. Le détail permet de retrouver le budget, les dépenses et les charges. Le mode de confidentialité masque les montants dans les vues principales.
2. Le bouton **+** ouvre la saisie. Depuis un mois passé pris en charge, il invite à choisir le jour. **Voir tout** transmet le mois à la liste.
3. Touchez une dépense récente pour la modifier. Le formulaire propose les catégories fréquentes et permet de corriger la date d’un reçu.
4. Les confirmations de paiement, de liaison et de restauration indiquent leur effet. Quand une dépense vient d’être enregistrée, refuser sa liaison conserve la dépense.

## Langues et accessibilité

Les textes français servent de clés dans `lib/translations.dart`. Ajoutez les équivalents anglais et arabes avec les mêmes paramètres numérotés. Utilisez les outils communs de formatage des dates et montants. Testez l’arabe de droite à gauche, les notes longues, les petits écrans et le texte agrandi. Vérifiez les infobulles, les lecteurs d’écran et la navigation avec clavier ouvert. Le masquage visuel ne chiffre aucun fichier.
