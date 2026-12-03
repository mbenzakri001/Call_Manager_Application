# Connexion à Google Calendar

L'onglet **Calendrier** propose « Connecter Google Calendar ». Une fois que
l'utilisateur a donné l'accès (lecture seule), ses rendez-vous des 30
prochains jours sont importés puis resynchronisés toutes les 5 minutes. Ils
déclenchent le filtrage des appels comme les rendez-vous saisis dans l'app.

Les événements suivants ne sont pas importés, car ils ne rendent pas
l'utilisateur indisponible : journée entière, marqués « Disponible »,
annulés, ou refusés par l'utilisateur.

## Configuration (une seule fois)

Dans la [Google Cloud Console](https://console.cloud.google.com/) :

1. **Créer un projet** (ex. « Call Manager »).
2. **API et services → Bibliothèque** : activer **Google Calendar API**.
3. **Écran de consentement OAuth** : type *Externe*, renseigner le nom de
   l'app et l'e-mail d'assistance. Ajouter le champ d'application
   `.../auth/calendar.readonly`. Tant que l'app est en mode *Test*, ajouter
   les comptes Google autorisés dans **Utilisateurs test**.
4. **Identifiants → Créer → ID client OAuth** :
   - **Application Web** (obligatoire, sert au Web ET à Android) :
     - Origines JavaScript autorisées : `http://localhost` et
       `http://localhost:7357`.
     - Copier l'ID client (`xxxx.apps.googleusercontent.com`) dans
       `webClientId` de `lib/config/google_config.dart`.
   - **Android** (pour l'app sur téléphone) :
     - Nom du package : `com.itec4.call_manager`
     - Empreinte SHA-1 du certificat de debug :
       `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android`
       (sur le PC qui compile l'APK ; chaque PC a sa propre clé de debug).

## Lancer

- **Web** : le port doit être fixe pour correspondre aux origines autorisées :

  ```sh
  flutter run -d chrome --web-hostname localhost --web-port 7357
  ```

  Sur le Web, Google ne renouvelle pas l'accès en silence : au bout d'une
  heure, la carte affiche « Se reconnecter ». Les rendez-vous déjà importés
  restent pris en compte en attendant.

- **Android** : `flutter run`. L'accès est repris automatiquement au
  démarrage suivant.

## Dépannage

- `canceled` juste après le choix du compte sur Android : SHA-1 ou nom de
  package incorrect dans le client Android, ou `webClientId` erroné.
- `redirect_uri_mismatch` / `origin_mismatch` sur le Web : l'app ne tourne
  pas sur une origine autorisée (vérifier le port).
- `access_denied` : le compte n'est pas dans les utilisateurs test.
