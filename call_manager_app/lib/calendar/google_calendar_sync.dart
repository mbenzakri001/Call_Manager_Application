import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import '../config/google_config.dart';
import '../core/call_decision.dart';
import '../core/google_events.dart';

enum GoogleCalendarStatus {
  /// Pas d'ID client dans google_config.dart.
  notConfigured,

  /// L'utilisateur n'a pas (encore) donné l'accès.
  disconnected,
  connecting,
  connected,

  /// L'accès a expiré (Web : au bout d'une heure) : il faut se reconnecter.
  expired,
  error,
}

/// Lit les rendez-vous de l'agenda Google principal de l'utilisateur, une fois
/// qu'il a donné l'accès (lecture seule), puis les resynchronise toutes les
/// [GoogleConfig.refreshEvery] tant que l'app est ouverte.
class GoogleCalendarSync extends ChangeNotifier {
  GoogleCalendarSync({required this.onAppointments, http.Client? client})
      : _http = client ?? http.Client();

  /// Reçoit la liste complète des rendez-vous Google à chaque synchro
  /// (liste vide à la déconnexion).
  final void Function(List<Appointment>) onAppointments;
  final http.Client _http;

  static const _scopes = [GoogleConfig.calendarScope];

  GoogleCalendarStatus status = GoogleConfig.isConfigured
      ? GoogleCalendarStatus.disconnected
      : GoogleCalendarStatus.notConfigured;
  String? lastError;
  DateTime? lastSync;
  int eventCount = 0;

  bool get isConnected => status == GoogleCalendarStatus.connected;

  Future<void>? _initialized;
  Timer? _timer;
  bool _syncing = false;

  GoogleSignInAuthorizationClient get _authz =>
      GoogleSignIn.instance.authorizationClient;

  Future<void> _ensureInitialized() => _initialized ??=
      GoogleSignIn.instance.initialize(
        clientId: kIsWeb ? GoogleConfig.webClientId : null,
        serverClientId: kIsWeb ? null : GoogleConfig.webClientId,
      );

  /// Au démarrage : si l'accès a déjà été donné, on reprend la synchro sans
  /// rien demander à l'utilisateur.
  Future<void> start() async {
    if (!GoogleConfig.isConfigured) return;
    try {
      await _ensureInitialized();
      final auth = await _authz.authorizationForScopes(_scopes);
      if (auth != null) await _onAuthorized(auth.accessToken);
    } catch (e) {
      // Pas d'accès silencieux possible : l'utilisateur cliquera sur
      // « Connecter Google Calendar ».
      debugPrint('Google Calendar (démarrage) : $e');
    }
  }

  /// Bouton « Connecter Google Calendar » : ouvre la fenêtre Google où
  /// l'utilisateur choisit son compte et autorise la lecture de son agenda.
  /// À appeler depuis un clic (exigé par le navigateur sur le Web).
  Future<void> connect() async {
    if (!GoogleConfig.isConfigured) return;
    _setStatus(GoogleCalendarStatus.connecting);
    try {
      await _ensureInitialized();
      final auth = await _authz.authorizeScopes(_scopes);
      await _onAuthorized(auth.accessToken);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        _setStatus(GoogleCalendarStatus.disconnected);
      } else {
        _fail(e.description ?? e.code.name);
      }
    } catch (e) {
      _fail('$e');
    }
  }

  /// Bouton « Déconnecter » : retire l'accès et les rendez-vous Google.
  Future<void> disconnect() async {
    _timer?.cancel();
    try {
      await GoogleSignIn.instance.disconnect();
    } catch (e) {
      debugPrint('Google Calendar (déconnexion) : $e');
    }
    onAppointments(const []);
    eventCount = 0;
    lastSync = null;
    lastError = null;
    _setStatus(GoogleCalendarStatus.disconnected);
  }

  /// Relit l'agenda (bouton « Synchroniser » et minuterie).
  Future<void> sync() async {
    if (_syncing || !GoogleConfig.isConfigured) return;
    _syncing = true;
    try {
      final auth = await _authz.authorizationForScopes(_scopes);
      if (auth == null) {
        _expired();
        return;
      }
      await _fetch(auth.accessToken, retryOnUnauthorized: true);
    } catch (e) {
      _fail('$e');
    } finally {
      _syncing = false;
    }
  }

  Future<void> _onAuthorized(String token) async {
    _timer?.cancel();
    _timer = Timer.periodic(GoogleConfig.refreshEvery, (_) => sync());
    _syncing = true;
    try {
      await _fetch(token, retryOnUnauthorized: true);
    } finally {
      _syncing = false;
    }
  }

  Future<void> _fetch(String token, {required bool retryOnUnauthorized}) async {
    final now = DateTime.now();
    final items = <dynamic>[];
    String? pageToken;

    do {
      final uri = Uri.https(
        'www.googleapis.com',
        '/calendar/v3/calendars/primary/events',
        {
          // Depuis le début de la journée, pour afficher aussi le rendez-vous
          // en cours.
          'timeMin': DateTime(now.year, now.month, now.day)
              .toUtc()
              .toIso8601String(),
          'timeMax': now
              .add(const Duration(days: GoogleConfig.daysAhead))
              .toUtc()
              .toIso8601String(),
          'singleEvents': 'true', // déplie les événements récurrents
          'orderBy': 'startTime',
          'maxResults': '250',
          'pageToken': ?pageToken,
        },
      );
      final res =
          await _http.get(uri, headers: {'Authorization': 'Bearer $token'});

      if (res.statusCode == 401 || res.statusCode == 403) {
        // Jeton expiré ou révoqué depuis le compte Google.
        await _authz.clearAuthorizationToken(accessToken: token);
        final fresh =
            retryOnUnauthorized ? await _authz.authorizationForScopes(_scopes) : null;
        if (fresh == null) {
          _expired();
        } else {
          await _fetch(fresh.accessToken, retryOnUnauthorized: false);
        }
        return;
      }
      if (res.statusCode != 200) {
        _fail('Google Calendar a répondu ${res.statusCode}');
        return;
      }

      final body = jsonDecode(res.body) as Map<String, dynamic>;
      items.addAll(body['items'] as List? ?? const []);
      pageToken = body['nextPageToken'] as String?;
    } while (pageToken != null);

    final appointments = appointmentsFromGoogleEvents(items);
    onAppointments(appointments);
    eventCount = appointments.length;
    lastSync = DateTime.now();
    lastError = null;
    _setStatus(GoogleCalendarStatus.connected);
  }

  /// On garde les derniers rendez-vous connus : ils restent valables pour le
  /// filtrage des appels en attendant la reconnexion.
  void _expired() {
    _timer?.cancel();
    _setStatus(GoogleCalendarStatus.expired);
  }

  void _fail(String message) {
    lastError = message;
    _setStatus(GoogleCalendarStatus.error);
  }

  void _setStatus(GoogleCalendarStatus s) {
    status = s;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _http.close();
    super.dispose();
  }
}
