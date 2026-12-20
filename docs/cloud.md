# Local et Cloud Premium

Au premier démarrage, choisissez **Continuer sans compte**. Les anciens profils locaux restent accessibles par e-mail. Consultez les guides de [saisie vocale](photo_expense.md) et de [restauration par fichier](recovery.md).

## Démonstration Android en Wi-Fi

Connectez le PC et les téléphones au même réseau Wi-Fi de confiance. Le PC héberge le serveur et SQLite. Le coach OpenAI et le scanner IA Premium nécessitent Internet sur le PC. Node.js 24 et OpenSSL (fourni avec Git pour Windows) suffisent pour le serveur.

Dans PowerShell à la racine du projet, lancez le serveur.

```powershell
.\server\wifi.cmd
```

Créez un compte à la première utilisation avec un mot de passe de 12 à 256 caractères. Si une base existe déjà, répondez **y** pour ajouter un compte. À la question « Enable Premium? », appuyez sur Entrée pour un compte gratuit ou répondez **y** pour un compte Premium. La clé OpenAI est facultative. Gardez le terminal ouvert. Ctrl+C arrête le serveur.

Pour construire l’APK dans un deuxième terminal, lancez la commande suivante.

```powershell
.\server\wifi.cmd -Build
```

Installez `build/app/outputs/flutter-apk/app-debug.apk` sur chaque téléphone. Utilisez le formulaire unique **Se connecter** sur l’écran d’accueil ou dans **Paramètres → Mon profil → Se connecter à un compte**. **Créer un compte gratuit** enregistre le compte sur le serveur. Les anciens profils locaux restent accessibles par le même formulaire si leurs identifiants ne correspondent pas à un compte serveur. Les étapes d’importation, de synchronisation et de déconnexion ci-dessous s’appliquent aussi en Wi-Fi. Pour simuler une coupure, désactivez puis réactivez le Wi-Fi du téléphone.

Le serveur écoute uniquement sur l’adresse IPv4 Wi-Fi du PC, port TCP 8787. Si votre carte réseau porte un autre nom, ajoutez `-Address 192.168.0.105` aux deux commandes en adaptant l’adresse. Réservez cette adresse dans le routeur ou reconstruisez et réinstallez l’APK si elle change. Après un an, le renouvellement du certificat nécessite aussi une reconstruction. Ne partagez pas le dossier `server/.lan` qui contient la clé privée. L’APK embarque uniquement le certificat public et l’adresse.

En cas d’échec, vérifiez que le réseau autorise les communications entre appareils. Sur un réseau privé de confiance, vérifiez que le pare-feu autorise Node.js sur le port TCP 8787 depuis le sous-réseau local. N’ouvrez aucun port sur le routeur. L’APK Wi-Fi reste distinct de la configuration USB par défaut.

## Paiement de démonstration

En invité, ouvrez **Passer à Premium** et utilisez le code de démonstration `424242`. Le montant fictif est de 29 MAD. Seul le badge local change. Aucun compte, débit ou droit d’accès au serveur n’est créé.

Pour tester le changement de formule d’un compte connecté, utilisez un serveur de démonstration.

Arrêtez le serveur avec Ctrl+C. Pour autoriser la simulation uniquement pendant la démonstration, lancez la commande suivante depuis la racine du projet.

```powershell
.\server\wifi.cmd -DemoPayments
```

Connectez-vous avec un compte gratuit. Dans **Paramètres → Mon profil → Passer à Premium**, vérifiez l’adresse puis choisissez **Simuler le paiement**. Utilisez le code affiché pour confirmer les 29 MAD fictifs. Aucun numéro bancaire n’est demandé et aucun débit n’a lieu. Après confirmation, le serveur enregistre réellement le statut Premium. Activez séparément la synchronisation si vous souhaitez transférer les données.

Ce mode permet à tout compte connecté de passer à Premium. Utilisez-le sur un réseau de confiance. Les appels au coach et au scanner IA peuvent entraîner des frais OpenAI si une clé est configurée. Relancez sans l’option pour désactiver le paiement simulé. Les comptes déjà passés à Premium le restent.

### Mot de passe oublié

Sur le PC qui héberge la base, utilisez `.\server\wifi.cmd -ResetPassword`. Saisissez l’adresse du compte existant et le nouveau mot de passe au clavier. Le compte, la formule et les données sont conservés. Les anciennes sessions expirent. Cette commande concerne les comptes serveur uniquement.

## Statut du compte

**Paramètres → Mon profil** affiche le compte, la formule et les fonctionnalités disponibles. Les profils locaux existants restent distincts des comptes créés sur le serveur Wi-Fi.

Un compte gratuit peut se connecter et utiliser les fonctions locales. Les dépenses, budgets et règles restent sur cet appareil. Pour une démonstration, changez la formule dans un deuxième terminal depuis la racine du projet.

```powershell
node server/cloud.mjs enable demo@example.org
node server/cloud.mjs disable demo@example.org
```

Remplacez l’adresse par celle du compte et exécutez une seule commande à la fois. Appuyez sur **Actualiser le statut** dans le profil. Après un passage de Gratuit à Premium, **Activer la synchronisation** autorise l’envoi des données. Le retour à Gratuit conserve la session et bloque immédiatement les routes de synchronisation et de coach en ligne. La vérification automatique a lieu toutes les 30 secondes pendant une session active. Après un redémarrage, reconnectez-vous pour vérifier la formule.

## Variante Android par USB

Utilisez Node.js 24 et un téléphone en débogage USB. Dans PowerShell à la racine du projet, créez un compte de démonstration avec un mot de passe de 12 à 256 caractères.

```powershell
$secret = Read-Host 'Mot de passe Cloud' -AsSecureString
$env:CLOUD_PASSWORD = [System.Net.NetworkCredential]::new('', $secret).Password
try { node server/cloud.mjs create demo@example.org }
finally { Remove-Item Env:CLOUD_PASSWORD }
.\server\start.cmd
```

Le lanceur configure ADB et demande la clé OpenAI dans le terminal du serveur. Une clé vide permet de tester uniquement la synchronisation. Gardez ce terminal ouvert et lancez `flutter run` dans un second terminal.

1. Ajoutez une dépense en Local. Dans **Paramètres → Mon profil → Se connecter à un compte**, connectez-vous et choisissez si vous voulez importer le profil actif. L’original local reste séparé. Le choix concerne la première création de la copie Cloud sur cet appareil.
2. Activez explicitement la synchronisation sur un compte Premium. Utilisez **Synchroniser et restaurer** puis ouvrez le même compte sur un autre appareil connecté au serveur. La restauration fusionne la dernière sauvegarde avec les modifications de l’appareil. Elle ne restaure pas une ancienne version.
3. Débranchez le câble, modifiez une dépense, puis reconnectez le téléphone et relancez `adb reverse tcp:8787 tcp:8787`. La synchronisation reprend à l’ouverture de l’application, à la demande et toutes les 30 secondes en premier plan pendant la session.
4. Dans le Coach, activez OpenAI après lecture du consentement. Pour suspendre l’accès, lancez `node server/cloud.mjs disable demo@example.org`. Utilisez `enable` pour le rétablir.
5. À la déconnexion, conservez ou supprimez la copie Cloud. La suppression locale abandonne les changements en attente. Les données du profil Local initial et du serveur sont préservées.

## Portée et exploitation

SQLite conserve les dépenses, budgets et règles par compte. Les déclencheurs enregistrent les changements et suppressions dans sync_state. Chaque échange envoie jusqu’à 250 changements et récupère l’état complet du compte. L’horodatage le plus récent gagne, le serveur départage les égalités. Réglez les horloges des appareils automatiquement. Les plafonds, objectifs, échéanciers, photos, notifications et charges fixes restent hors de la synchronisation. Les préférences du Coach et l’historique Wallet sont propres au profil. Pour conserver les données financières locales, créez un [fichier de sauvegarde](recovery.md).

La pause de synchronisation persiste pour le profil. Elle conserve la copie sur le serveur. Vérifiez la date de dernière réussite avant de supprimer la copie locale. Le Coach, la voix et le scanner peuvent toujours effectuer leurs propres requêtes si vous choisissez leurs fonctions en ligne.

Les jetons restent en mémoire pendant 24 heures au maximum. Après redémarrage du serveur ou de l’application, reconnectez-vous dans les paramètres pour reprendre les échanges. Le profil actif reste accessible hors ligne. La déconnexion hors ligne efface le jeton du téléphone sans révocation immédiate sur le serveur.

Pour un serveur distant, exposez le service local derrière un proxy HTTPS et compilez avec `--dart-define=COACH_URL=https://votre-domaine.example/coach`. Les routes POST login, sync et logout sont à côté de coach. Définissez OPENAI_API_KEY sur le serveur uniquement. Protégez et sauvegardez le fichier server/finfloussi.sqlite ou définissez CLOUD_DB avec un chemin absolu. Cette version de démonstration utilise un processus Node et une gestion manuelle des comptes Premium sans paiement intégré.
