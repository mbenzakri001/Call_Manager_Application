/// Connexion à Google Calendar.
///
/// [webClientId] est l'ID client OAuth de type « Application Web » créé dans
/// la Google Cloud Console (voir docs/google_calendar.md). Il sert :
///  - sur le Web, d'ID client ;
///  - sur Android, de « serverClientId » (le client Android, lui, est reconnu
///    grâce au nom de package + empreinte SHA-1 du certificat).
///
/// Vide : la synchro Google Calendar est désactivée dans l'app.
class GoogleConfig {
  static const String webClientId = '';

  /// Lecture seule de l'agenda : l'app ne modifie jamais Google Calendar.
  static const String calendarScope =
      'https://www.googleapis.com/auth/calendar.readonly';

  /// Fenêtre synchronisée : de maintenant à [daysAhead] jours.
  static const int daysAhead = 30;

  /// Fréquence de resynchronisation tant que l'app est ouverte.
  static const Duration refreshEvery = Duration(minutes: 5);

  static bool get isConfigured => webClientId.isNotEmpty;
}
