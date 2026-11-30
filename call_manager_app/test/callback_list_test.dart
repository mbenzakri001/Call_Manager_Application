import 'package:call_manager/core/call_decision.dart';
import 'package:call_manager/core/callback_list.dart';
import 'package:call_manager/core/decision_log.dart';
import 'package:call_manager/sip/sip_service.dart';
import 'package:call_manager/ui/phone_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime(2026, 11, 30, 14, 0);
final rdv = Appointment(start: t0, end: t0.add(const Duration(hours: 1)));

DecisionLogEntry busy(String n, int min) => DecisionLogEntry(
  time: t0.add(Duration(minutes: min)),
  callerNumber: n,
  decision: RejectBusy(n, 'Client A', rdv, ResponseMode.sms, 'msg'),
  ruleName: 'En rendez-vous',
);

DecisionLogEntry ring(String n, int min) => DecisionLogEntry(
  time: t0.add(Duration(minutes: min)),
  callerNumber: n,
  decision: LetRing(n, 'Client A'),
  ruleName: 'Par défaut',
);

DecisionLogEntry blocked(String n, int min) => DecisionLogEntry(
  time: t0.add(Duration(minutes: min)),
  callerNumber: n,
  decision: RejectBlocked(n),
  ruleName: 'Liste noire',
);

DecisionLogEntry dnd(String n, int min) => DecisionLogEntry(
  time: t0.add(Duration(minutes: min)),
  callerNumber: n,
  decision: RejectDoNotDisturb(n, 'msg'),
  ruleName: 'Ne pas déranger',
);

/// L'historique est rangé du plus récent au plus ancien.
List<DecisionLogEntry> hist(List<DecisionLogEntry> oldestFirst) =>
    oldestFirst.reversed.toList();

void main() {
  test('2 refus de 1001 en rendez-vous -> 1 rappel, 2 appels', () {
    final list = pendingCallbacks(hist([busy('1001', 1), busy('1001', 5)]), {});
    expect(list, hasLength(1));
    expect(list.single.displayName, 'Client A');
    expect(list.single.missedCount, 2);
    expect(list.single.lastTime, t0.add(const Duration(minutes: 5)));
  });

  test('refus puis sonnerie -> plus rien à rappeler', () {
    expect(
      pendingCallbacks(hist([busy('1001', 1), ring('1001', 5)]), {}),
      isEmpty,
    );
  });

  test('sonnerie puis refus -> à rappeler', () {
    expect(
      pendingCallbacks(hist([ring('1001', 1), busy('1001', 5)]), {}),
      hasLength(1),
    );
  });

  test('numéro bloqué -> ignoré', () {
    expect(pendingCallbacks(hist([blocked('1002', 1)]), {}), isEmpty);
  });

  test('Ne pas déranger, inconnu -> affiché par son numéro', () {
    final list = pendingCallbacks(hist([dnd('1002', 1)]), {});
    expect(list.single.displayName, '1002');
    expect(list.single.reason, 'Refusé : ne pas déranger');
  });

  test('plusieurs appelants -> le plus récent en premier', () {
    final list = pendingCallbacks(hist([busy('1001', 1), dnd('1002', 3)]), {});
    expect(list.map((c) => c.callerNumber), ['1002', '1001']);
  });

  test('déjà traité -> ignoré, jusqu\'au prochain refus', () {
    final handled = {'1001': t0.add(const Duration(minutes: 10))};
    expect(
      pendingCallbacks(hist([busy('1001', 1), busy('1001', 5)]), handled),
      isEmpty,
    );

    final list = pendingCallbacks(
      hist([busy('1001', 1), busy('1001', 5), busy('1001', 12)]),
      handled,
    );
    expect(list.single.missedCount, 1);
  });

  test('numéro sous forme d\'URI SIP -> même appelant', () {
    final list = pendingCallbacks(
      hist([busy('1001', 1), busy('sip:1001@192.168.51.205', 2)]),
      {},
    );
    expect(list.single.missedCount, 2);
  });

  testWidgets('Téléphone : carte À rappeler après le rendez-vous', (
    tester,
  ) async {
    final sip = SipService();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: sip,
            builder: (_, _) => PhonePage(sip: sip),
          ),
        ),
      ),
    );

    // Un appel de 1001 refusé pendant le rendez-vous.
    sip.startMeeting(const Duration(minutes: 30));
    final now = DateTime.now();
    sip.history.insert(
      0,
      DecisionLogEntry(
        time: now,
        callerNumber: '1001',
        decision: RejectBusy(
          '1001',
          'Client A',
          sip.currentAppointment!,
          ResponseMode.sms,
          'msg',
        ),
        ruleName: 'En rendez-vous',
      ),
    );
    sip.notifyListeners();
    await tester.pump();
    expect(find.byType(CallbackCard), findsNothing); // encore en rdv

    sip.endMeeting();
    await tester.pump();
    expect(find.text('À rappeler (1)'), findsOneWidget);
    expect(find.text('Client A'), findsOneWidget);

    await tester.tap(find.byTooltip('Retirer de la liste'));
    await tester.pump();
    expect(find.byType(CallbackCard), findsNothing);
  });
}
