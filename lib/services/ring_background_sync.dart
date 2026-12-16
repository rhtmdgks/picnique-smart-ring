import 'ring_diagnostics.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../integrations/rwfit/ring_backend.dart';
import 'ring_session_arbiter.dart';

enum RingSyncStatus { idle, syncing, done, error }

/// Shares sync progress and one pending foreground request across tab changes.
class RingSyncController with ChangeNotifier {
  RingSyncController() {
    _session?.addListener(_onRwfit);
    _arbiter.addListener(_tryAutomaticRefresh);
    _onRwfit();
  }

  final _session = RingBackend.rwfit;
  final _arbiter = RingSessionArbiter.instance;
  bool _startupRequested = false;
  bool _pending = false;
  bool _foreground = true;
  bool _active = true;
  bool _seenReady = false;
  Timer? _retry;
  int _retryStep = 0;
  bool _recovering = false;
  bool _retryExpedited = false;
  static const _retryDelays = [3, 8, 20, 45, 120];

  void _deferRetry() {
    if (!_active || _session?.userDisconnected != false) return;
    _recovering = true;
    RingDiagnostics.instance.note(Observation.historyRetry);
    _retry?.cancel();
    final delay = _retryDelays[_retryStep];
    if (_retryStep < _retryDelays.length - 1) _retryStep++;
    _retry = Timer(Duration(seconds: delay), () {
      _retry = null;
      if (!_active || _session?.userDisconnected != false) return;
      _pending = true;
      _tryAutomaticRefresh();
    });
  }

  void _resetRetry() {
    _retry?.cancel();
    _retry = null;
    _retryStep = 0;
    _recovering = false;
    _retryExpedited = false;
  }

  RingSyncStatus _status = RingSyncStatus.idle;
  Object? _error;

  RingSyncStatus get status => _status;
  Object? get error => _error;
  bool get isSyncing => _status == RingSyncStatus.syncing;

  void requestStartupRefresh() {
    if (_startupRequested) return;
    _startupRequested = true;
    RingDiagnostics.instance.note(Observation.startupRefresh);
    _requestRefresh();
  }

  void requestHealthcareEntryRefresh() {
    RingDiagnostics.instance.note(Observation.entryRefresh);
    _requestRefresh(expedite: true);
  }

  void _requestRefresh({bool expedite = false}) {
    final session = _session;
    if (!_active ||
        session == null ||
        session.userDisconnected ||
        session.syncing ||
        session.refreshInFlight) {
      if (_active && session != null) {
        RingDiagnostics.instance.note(
          session.userDisconnected ? Observation.blocked : Observation.joined,
          ready: session.ready,
          linked: session.connected,
        );
      }
      return;
    }
    if (!_foreground || !session.canRefreshHistory) {
      RingDiagnostics.instance.note(
        Observation.deferred,
        ready: session.ready,
        linked: session.connected,
        foreground: _foreground,
      );
    }
    if (expedite && !_retryExpedited && _retry != null) {
      _retryExpedited = true;
      _retry?.cancel();
      _retry = null;
    }
    _pending = true;
    _tryAutomaticRefresh();
  }

  void setForeground(bool value) {
    _foreground = value;
    if (value) _tryAutomaticRefresh();
  }

  void _tryAutomaticRefresh() {
    final session = _session;
    if (!_active || !_pending || session == null || _retry != null) return;
    if (session.userDisconnected) {
      _pending = false;
      _resetRetry();
      return;
    }
    if (session.syncing || session.refreshInFlight) return;
    if (!_foreground || !session.canRefreshHistory) return;
    // Consume before starting. Session notifications can be synchronous.
    _pending = false;
    unawaited(
      session.refreshHistory(force: true).then<void>((_) {
        if (!_active) return;
        if (session.hasUnfilledKnownPeriodicGap || (_recovering && !session.lastSyncHadVitalSamples)) {
          // An empty reply after a transport failure is not recovered health data.
          _deferRetry();
        } else {
          _resetRetry();
        }
      }, onError: (Object _, StackTrace _) {
        _deferRetry();
      }),
    );
  }

  Future<void> refreshFromUser() async {
    final session = _session;
    if (session == null) return;
    if (session.canRefreshHistory || session.refreshInFlight) _pending = false;
    _resetRetry();
    RingDiagnostics.instance.note(Observation.userRefresh);
    try {
      await session.refreshHistory(userInitiated: true);
    } catch (_) {
      _deferRetry();
      rethrow;
    }
  }

  void _onRwfit() {
    final session = _session;
    if (session == null) return;
    if (session.userDisconnected) {
      _pending = false;
      _resetRetry();
    }
    if (!session.ready) {
      if (_seenReady && !session.userDisconnected) _pending = true;
      _seenReady = false;
    } else if (!_seenReady) {
      _seenReady = true;
    }
    final next = session.syncing
        ? RingSyncStatus.syncing
        : session.syncError != null
        ? RingSyncStatus.error
        : session.hasSyncedHistory
        ? RingSyncStatus.done
        : RingSyncStatus.idle;
    if (_status != next) {
      _status = next;
      _error = session.syncError;
      notifyListeners();
    }
    _tryAutomaticRefresh();
  }

  @override
  void dispose() {
    _active = false;
    _resetRetry();
    _session?.removeListener(_onRwfit);
    _arbiter.removeListener(_tryAutomaticRefresh);
    super.dispose();
  }

  Future<void> run(MethodChannel platform) async {
    if (_session != null) {
      await _session.refreshHistory();
      return;
    }
    _status = RingSyncStatus.done;
    _error = null;
    notifyListeners();
  }

  void reset() {
    _status = RingSyncStatus.idle;
    _error = null;
    notifyListeners();
  }
}
