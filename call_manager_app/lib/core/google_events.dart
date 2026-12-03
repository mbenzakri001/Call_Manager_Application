// Conversion des événements de l'API Google Calendar (events.list) en
// rendez-vous de l'app. Fonction pure : testable sans réseau.

import 'call_decision.dart';

/// Rendez-vous correspondant aux événements [items] de la réponse JSON de
/// `GET /calendars/primary/events`.
///
/// Sont ignorés, car ils ne rendent pas l'utilisateur indisponible :
///  - les événements « toute la journée » (pas d'heure de début/fin) ;
///  - les événements marqués « Disponible » (transparency = transparent) ;
///  - les événements annulés ou que l'utilisateur a refusés.
List<Appointment> appointmentsFromGoogleEvents(List<dynamic> items) {
  final result = <Appointment>[];
  for (final item in items) {
    if (item is! Map) continue;
    if (item['status'] == 'cancelled') continue;
    if (item['transparency'] == 'transparent') continue;
    if (_declinedByMe(item)) continue;

    final start = _dateTime(item['start']);
    final end = _dateTime(item['end']);
    if (start == null || end == null || !end.isAfter(start)) continue;

    final summary = (item['summary'] as String?)?.trim();
    result.add(Appointment(
      title: (summary == null || summary.isEmpty) ? 'Rendez-vous' : summary,
      start: start,
      end: end,
      googleId: item['id'] as String? ?? '${start.toIso8601String()}-$summary',
    ));
  }
  result.sort((a, b) => a.start.compareTo(b.start));
  return result;
}

/// `{"dateTime": "2026-12-03T14:00:00+01:00"}` → heure locale.
/// `{"date": "2026-12-03"}` (toute la journée) → null.
DateTime? _dateTime(dynamic field) {
  if (field is! Map) return null;
  final value = field['dateTime'];
  if (value is! String) return null;
  return DateTime.tryParse(value)?.toLocal();
}

bool _declinedByMe(Map item) {
  final attendees = item['attendees'];
  if (attendees is! List) return false;
  return attendees.any((a) =>
      a is Map && a['self'] == true && a['responseStatus'] == 'declined');
}
