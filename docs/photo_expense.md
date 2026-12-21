# Saisie par reçu et par voix sur Android

## Reçu

Ouvrez le scanner et choisissez une photo ou la caméra. La reconnaissance locale utilise ML Kit. Vérifiez le marchand, le montant en MAD, la catégorie et la date, surtout si le document contient plusieurs totaux ou une devise étrangère. Modifiez la date dans le formulaire avant de valider. Consultez les avertissements de doublon.

Un compte Premium connecté permet de choisir l’analyse distante. Dans ce mode, le serveur reçoit l’image pour l’analyser avec le service configuré. Utilisez des reçus fictifs pour vos essais. Le choix de synchroniser le journal est indépendant de l’analyse des images.

En développement, les reçus de démonstration sont fournis par la configuration Android de débogage. Les totaux de référence sont 39,50 MAD pour le marché et le reçu incliné, 120 MAD pour le restaurant et 299 MAD pour le casque. Vérifiez également les reçus illisibles, les refus de permission et le retour dans l’application après interruption.

## Voix

Touchez le micro dans le formulaire et dictez par exemple « café 18 dirhams ». Touchez **Arrêter** dès que vous avez terminé. La durée maximale est de 20 secondes. En local, vous pouvez marquer une pause entre le libellé et le montant pendant la même dictée. Le téléphone peut prendre un court instant pour terminer la dernière phrase.

En mode Premium connecté, vérifiez que vous souhaitez transmettre l’enregistrement puis touchez **Envoyer** pour lancer la transcription. Vous pouvez annuler avant l’envoi. Dans les deux modes, relisez le texte, le montant proposé, la date et la catégorie. Corrigez les champs puis enregistrez.

- Le mode local demande Android 12 ou supérieur, le moteur de reconnaissance sur l’appareil et la langue hors ligne correspondante.
- La transcription Premium envoie l’enregistrement au même serveur que le Coach. Elle requiert une connexion et les droits Premium serveur. Elle fonctionne sans installer le modèle vocal local.
- Si le micro est refusé, si la langue manque ou si le service distant échoue, saisissez les champs manuellement.

Le [fichier de sauvegarde](recovery.md) inclut les dépenses enregistrées. Il exclut les photos et enregistrements audio. Voir la [configuration du serveur](cloud.md).
