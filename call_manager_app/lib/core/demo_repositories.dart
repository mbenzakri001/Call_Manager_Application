// Contacts et calendrier propres à l'app, en mémoire.
// Ils respectent les mêmes contrats que de futurs vrais contacts/calendrier
// du téléphone (ContactsRepository, CalendarRepository).

import 'call_decision.dart';
import 'call_decision_engine.dart';
import 'phone_utils.dart';

/// Carnet de contacts : 1001 est connu, 1002 ne l'est pas.
class DemoContacts implements ContactsRepository {
  final Map<String, String> byNumber = {'1001': 'Client A'};

  @override
  Future<String?> findNameByNumber(String number) async {
    for (final e in byNumber.entries) {
      if (samePhone(e.key, number)) return e.value;
    }
    return null;
  }
}

/// Calendrier : une liste de rendez-vous.
class DemoCalendar implements CalendarRepository {
  final List<Appointment> appointments = [];

  /// Rendez-vous en cours à l'instant [at], ou null si libre.
  Appointment? appointmentAt(DateTime at) {
    for (final a in appointments) {
      if (!a.start.isAfter(at) && a.end.isAfter(at)) return a;
    }
    return null;
  }

  void add(Appointment appointment) {
    appointments
      ..add(appointment)
      ..sort((a, b) => a.start.compareTo(b.start));
  }

  void remove(Appointment appointment) => appointments.remove(appointment);

  /// Remplace tous les rendez-vous venus de Google Calendar par [fromGoogle]
  /// (liste vide : on retire tout ce qui venait de Google).
  void replaceGoogleAppointments(List<Appointment> fromGoogle) {
    appointments
      ..removeWhere((a) => a.fromGoogle)
      ..addAll(fromGoogle.map(_withEarlyEnd))
      ..sort((a, b) => a.start.compareTo(b.start));
  }

  /// Rendez-vous Google terminés plus tôt avec « Terminer maintenant » :
  /// la synchro suivante ne doit pas les rallonger.
  final Map<String, DateTime> _endedEarly = {};

  Appointment _withEarlyEnd(Appointment a) {
    final end = _endedEarly[a.googleId];
    if (end == null || !end.isBefore(a.end)) return a;
    return Appointment(
        title: a.title, start: a.start, end: end, googleId: a.googleId);
  }

  /// Démarre un rendez-vous maintenant, pour la durée indiquée.
  void startMeeting(Duration duration, {String title = 'Réunion'}) {
    final now = DateTime.now();
    add(Appointment(title: title, start: now, end: now.add(duration)));
  }

  /// Termine maintenant le rendez-vous en cours : on redevient disponible.
  void endCurrentMeeting() {
    final now = DateTime.now();
    final current = appointmentAt(now);
    if (current == null) return;
    if (current.googleId != null) _endedEarly[current.googleId!] = now;
    final i = appointments.indexOf(current);
    appointments[i] = Appointment(
      title: current.title,
      start: current.start,
      end: now,
      googleId: current.googleId,
    );
  }

  @override
  Future<Appointment?> currentAppointment(DateTime at) async =>
      appointmentAt(at);
}

/// Liste noire et favoris de l'app.
class DemoCallerLists implements CallerListsRepository {
  final Set<String> blocked = {};
  final Set<String> favorites = {};

  static bool _contains(Set<String> set, String number) =>
      set.any((n) => samePhone(n, number));

  bool blockedSync(String number) => _contains(blocked, number);
  bool favoriteSync(String number) => _contains(favorites, number);

  @override
  Future<bool> isBlocked(String number) async => blockedSync(number);

  @override
  Future<bool> isFavorite(String number) async => favoriteSync(number);
}
