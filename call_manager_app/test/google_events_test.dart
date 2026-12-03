import 'package:call_manager/core/call_decision.dart';
import 'package:call_manager/core/demo_repositories.dart';
import 'package:call_manager/core/google_events.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> event(String id, String start, String end,
        {Map<String, dynamic> extra = const {}}) =>
    {
      'id': id,
      'summary': 'Réunion $id',
      'start': {'dateTime': start},
      'end': {'dateTime': end},
      ...extra,
    };

void main() {
  test('un événement horaire devient un rendez-vous Google', () {
    final list = appointmentsFromGoogleEvents([
      event('a', '2026-12-03T14:00:00Z', '2026-12-03T15:00:00Z'),
    ]);
    expect(list, hasLength(1));
    expect(list.single.title, 'Réunion a');
    expect(list.single.googleId, 'a');
    expect(list.single.fromGoogle, isTrue);
    expect(list.single.start, DateTime.utc(2026, 12, 3, 14).toLocal());
  });

  test('ignore journée entière, « disponible », annulé et refusé', () {
    final list = appointmentsFromGoogleEvents([
      {
        'id': 'allday',
        'start': {'date': '2026-12-03'},
        'end': {'date': '2026-12-04'},
      },
      event('free', '2026-12-03T09:00:00Z', '2026-12-03T10:00:00Z',
          extra: {'transparency': 'transparent'}),
      event('cancel', '2026-12-03T09:00:00Z', '2026-12-03T10:00:00Z',
          extra: {'status': 'cancelled'}),
      event('declined', '2026-12-03T09:00:00Z', '2026-12-03T10:00:00Z',
          extra: {
            'attendees': [
              {'self': true, 'responseStatus': 'declined'},
            ],
          }),
      event('ok', '2026-12-03T11:00:00Z', '2026-12-03T12:00:00Z'),
    ]);
    expect(list.map((a) => a.googleId), ['ok']);
  });

  test('sans titre : « Rendez-vous »', () {
    final list = appointmentsFromGoogleEvents([
      {
        'id': 'x',
        'start': {'dateTime': '2026-12-03T11:00:00Z'},
        'end': {'dateTime': '2026-12-03T12:00:00Z'},
      },
    ]);
    expect(list.single.title, 'Rendez-vous');
  });

  test('la synchro remplace les rdv Google et garde ceux saisis dans l\'app',
      () {
    final cal = DemoCalendar();
    final now = DateTime.now();
    final local = Appointment(
        title: 'Local', start: now, end: now.add(const Duration(hours: 1)));
    cal.add(local);

    Appointment g(String id) => Appointment(
        title: id,
        start: now.add(const Duration(hours: 2)),
        end: now.add(const Duration(hours: 3)),
        googleId: id);

    cal.replaceGoogleAppointments([g('g1'), g('g2')]);
    expect(cal.appointments, hasLength(3));
    cal.replaceGoogleAppointments([g('g3')]);
    expect(cal.appointments.map((a) => a.title), ['Local', 'g3']);
    cal.replaceGoogleAppointments(const []);
    expect(cal.appointments, [local]);
  });

  test('« Terminer maintenant » sur un rdv Google tient après resynchro', () {
    final cal = DemoCalendar();
    final now = DateTime.now();
    final google = Appointment(
      title: 'Google',
      start: now.subtract(const Duration(minutes: 10)),
      end: now.add(const Duration(hours: 1)),
      googleId: 'g',
    );
    cal.replaceGoogleAppointments([google]);
    expect(cal.appointmentAt(DateTime.now()), isNotNull);

    cal.endCurrentMeeting();
    cal.replaceGoogleAppointments([google]);
    expect(cal.appointmentAt(DateTime.now().add(const Duration(seconds: 1))),
        isNull);
  });
}
