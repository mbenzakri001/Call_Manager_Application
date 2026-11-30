// Liste « À rappeler » : les contacts refusés pendant un rendez-vous ou en
// Ne pas déranger, à rappeler une fois redevenu disponible.
//
// Elle est calculée à partir de l'historique des décisions, pas stockée.

import 'call_decision.dart';
import 'decision_log.dart';
import 'phone_utils.dart';

/// Un appelant à rappeler.
class CallbackItem {
  const CallbackItem({
    required this.callerNumber,
    required this.contactName,
    required this.missedCount,
    required this.lastTime,
    required this.reason,
  });

  final String callerNumber;

  /// Nom du contact, ou null si l'appelant est inconnu.
  final String? contactName;

  /// Nombre d'appels refusés depuis la dernière fois qu'on l'a traité.
  final int missedCount;

  /// Heure du dernier appel refusé.
  final DateTime lastTime;

  /// Pourquoi le dernier appel a été refusé ("Refusé : ne pas déranger"…).
  final String reason;

  String get displayName => contactName ?? callerNumber;
}

/// Appelants à rappeler, le plus récent en premier.
///
/// [history] : décisions du moteur, la plus récente en premier.
/// [handled] : numéro normalisé -> heure à laquelle on l'a rappelé ou ignoré ;
/// les appels antérieurs à cette heure ne comptent plus.
List<CallbackItem> pendingCallbacks(
  List<DecisionLogEntry> history,
  Map<String, DateTime> handled,
) {
  final pending = <String, CallbackItem>{};

  for (final entry in history.reversed) {
    final key = normalizePhone(entry.callerNumber);
    final since = handled[key];
    if (since != null && !entry.time.isAfter(since)) continue;

    switch (entry.decision) {
      case RejectBusy() || RejectDoNotDisturb():
        pending[key] = CallbackItem(
          callerNumber: entry.callerNumber,
          contactName: entry.contactName,
          missedCount: (pending[key]?.missedCount ?? 0) + 1,
          lastTime: entry.time,
          reason: decisionSummary(entry.decision),
        );
      // Il a fini par joindre l'utilisateur : plus besoin de rappeler.
      case LetRing():
        pending.remove(key);
      // Numéro bloqué : on ne le rappelle pas. Inconnu : il doit d'abord
      // se présenter par SMS.
      case RejectBlocked() || RejectUnknown():
        break;
    }
  }

  return pending.values.toList()
    ..sort((a, b) => b.lastTime.compareTo(a.lastTime));
}
