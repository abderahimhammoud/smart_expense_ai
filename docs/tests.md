# SmartExpense AI — Cahier de tests

## 1. Informations générales

- **Projet :** SmartExpense AI
- **Module :** M4 — Statistiques, Paramètres et QA
- **Responsable du cahier de tests :** M4 — Abdelkader Bendouad
- **Objectif :** vérifier le bon fonctionnement de l'application, détecter les anomalies et confirmer que les fonctionnalités respectent les résultats attendus.
- **Devise utilisée :** MAD

## 2. Consignes d'exécution

1. Lancer l'application sur l'émulateur Android.
2. Préparer les données nécessaires avant chaque test.
3. Suivre les étapes indiquées dans le tableau.
4. Comparer le résultat obtenu avec le résultat attendu.
5. Mettre le statut à `OK` uniquement si le résultat attendu est obtenu.
6. Mettre le statut à `KO` si le résultat est différent et décrire le problème dans la colonne « Observations ».
7. Ne jamais déclarer un test réussi sans l'avoir réellement exécuté.
8. Après une correction, relancer le test concerné.

### Légende des statuts

- `À faire` : test non encore exécuté.
- `OK` : test exécuté avec succès.
- `KO` : anomalie détectée.

## 3. Tableau des tests fonctionnels

| ID | Cas de test | Étapes à suivre | Résultat attendu | Testeur prévu | Statut |
|---|---|---|---|---|---|
| T01 ★ | Montant = 0 refusé | Ouvrir le formulaire d'ajout. Saisir « Taxi » comme description. Saisir 0 comme montant. Appuyer sur « Enregistrer ». | Un message d'erreur apparaît. Aucune dépense n'est créée. | M3 | À faire |
| T02 ★ | Montant négatif refusé | Ouvrir le formulaire. Saisir une description et le montant -25. Appuyer sur « Enregistrer ». | Un message d'erreur apparaît. Aucune dépense n'est créée. | M3 | À faire |
| T03 | Montant non numérique refusé | Saisir « abc » dans le champ montant, puis essayer d'enregistrer. | Le message « montant invalide » apparaît. Aucune dépense invalide n'est créée. | M3 | À faire |
| T04 | Description obligatoire | Laisser le champ description vide ou saisir uniquement des espaces. Compléter le montant et essayer d'enregistrer. | Le message « description obligatoire » apparaît. Aucune dépense n'est créée. | M3 | À faire |
| T05 ★ | Une dépense ajoutée modifie les totaux | Noter le total des dépenses et le reste disponible. Ajouter une dépense de 25 MAD. Consulter le Dashboard, la liste et les statistiques. | Le total augmente de 25 MAD dans les vues concernées. Le reste disponible diminue de 25 MAD. | M2/M4 | À faire |
| T06 ★ | La catégorie manuelle prime | Saisir la description « Taxi ». Vérifier que la suggestion est « Transport ». Choisir manuellement « Loisirs », puis enregistrer. | La dépense est enregistrée dans la catégorie « Loisirs », et non « Transport ». | M1/M3 | À faire |
| T07 ★ | Total par catégories = total général | Ouvrir les statistiques du mois de démonstration. Additionner les montants de toutes les catégories et comparer avec le total général. | La somme des catégories est égale au total général, au centime près. | M4 | À faire |
| T07b | Correction mémorisée | Saisir « Bus vers ENIAD ». Corriger la catégorie en « Études ». Activer « Mémoriser », puis saisir à nouveau la même description. | La suggestion devient « Études » grâce à la règle utilisateur mémorisée. | M1 | À faire |
| T08 | Suggestion « Bus vers ENIAD » | Saisir la description « Bus vers ENIAD » et consulter la suggestion de catégorie. | La catégorie suggérée est « Transport », avec la règle « bus » et la mention de simulation locale. | M1 | À faire |
| T09 | Modifier une dépense | Ouvrir une dépense existante de 25 MAD. Modifier son montant à 30 MAD et enregistrer. | Le nouveau montant est 30 MAD. Les totaux concernés sont mis à jour. | M3 | À faire |
| T10 | Supprimer une dépense | Sélectionner une dépense. Utiliser le geste de suppression prévu par l'application et confirmer. Vérifier ensuite l'action « Annuler » si elle est disponible. | La dépense disparaît et les totaux diminuent. L'action « Annuler » restaure la dépense. | M3 | À faire |
| T11 | Dépassement de budget | Définir un budget de 1 800 MAD. Ajouter des dépenses jusqu'à ce que le total dépasse 1 800 MAD. | La barre devient rouge, un bandeau d'alerte apparaît et le reste devient négatif. | M2 | À faire |
| T12 | Budget atteint exactement | Définir un budget. Ajouter des dépenses jusqu'à ce que le total soit exactement égal au budget. | Le reste est égal à 0. Il n'y a pas d'alerte de dépassement et le statut est orange. | M2/M1 | À faire |
| T13 | Recherche insensible à la casse et aux accents | Dans la recherche, saisir successivement « TAXI » et « cafe ». | La recherche retrouve « Taxi » et « Café ». | M3 | À faire |
| T14 | Filtres combinés | Sélectionner la catégorie « Transport », choisir le mois de novembre et saisir « bus » dans la recherche. | Seules les dépenses correspondant aux trois critères sont affichées. Le compteur est correct. | M3 | À faire |
| T15 | Tri par date | Afficher la liste des dépenses. Sélectionner le tri récent, puis le tri ancien. | L'ordre des dépenses change correctement selon le tri choisi. | M3 | À faire |
| T16 | Comparaison de deux périodes | Ouvrir les statistiques comparatives. Choisir octobre et novembre. Vérifier les différences en MAD et en pourcentage. Tester aussi une période vide. | Les écarts en MAD et en % sont corrects. Aucune erreur ne se produit si une période est vide. | M4 | À faire |
| T17 | Persistance des données | Ajouter une dépense. Fermer complètement l'application, puis la relancer. | La dépense ajoutée est toujours présente après le redémarrage. | M1 | À faire |
| T18 | Description inconnue | Ajouter une dépense avec la description « Cadeau anniversaire ». Consulter la suggestion. | La catégorie proposée est « Autres » et le message « aucune règle » apparaît. | M1 | À faire |
| T19 | Mention de simulation | Ouvrir le bandeau ou la zone de suggestion de catégorie. | La mention « Simulation locale — résultat illustratif » est visible. | M1 | À faire |
| T20 | Accents et casse | Tester successivement les descriptions « CAFÉ », « Café » et « cafe ». | Les trois écritures sont reconnues dans la même catégorie « Alimentation ». | M1 | À faire |
| T21 | Mois sans dépense | Sélectionner un mois qui ne contient aucune dépense. Ouvrir les statistiques correspondantes. | Les totaux sont à 0. Un EmptyState s'affiche. Aucun crash ni division par zéro ne se produit. | M2/M4 | À faire |
| T22 | Budget non défini / dictionnaire | Supprimer ou ne pas définir le budget. Vérifier le message affiché. Ensuite, essayer d'ajouter un mot-clé déjà présent dans le dictionnaire. | Le message « Définissez un budget » apparaît. Le mot-clé en doublon est refusé. | M4 | À faire |

**Remarque :** les tests marqués ★ sont exigés par le sujet, conformément au plan de tests du projet.

## 4. Suivi de l'exécution

Pour chaque test exécuté, compléter les informations suivantes :

| ID du test | Date d'exécution | Nom du testeur réel | Statut final | Observations / anomalie |
|---|---|---|---|---|
| Exemple : T01 | À compléter | À compléter | À faire | À compléter |

Cette section doit être mise à jour pendant la campagne réelle de tests. Ne pas inventer de dates, de résultats ou de noms de testeurs.

## 5. Gestion des anomalies

Lorsqu'un test échoue :

1. Mettre son statut à `KO`.
2. Décrire précisément le problème dans « Observations / anomalie ».
3. Indiquer les étapes qui permettent de reproduire le problème.
4. Informer le membre responsable de la fonctionnalité.
5. Attendre la correction.
6. Exécuter de nouveau le test.
7. Mettre le statut à `OK` uniquement après validation.

## 6. Règles de validation

Le cahier de tests est prêt pour la campagne lorsque :

- Tous les tests prévus sont documentés.
- Les étapes sont compréhensibles et reproductibles.
- Les résultats attendus sont définis.
- Les responsabilités prévues sont indiquées.
- Les statuts restent `À faire` tant que les tests ne sont pas exécutés.

**Important :** ce document prépare les tests. Il ne signifie pas que les fonctionnalités ont déjà été testées ou validées.

