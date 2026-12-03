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
  int _lastRecoveryRevision = 0;
  bool _pending = false;
  bool _foreground = true;
  bool _active = true;

  RingSyncStatus _status = RingSyncStatus.idle;
  Object? _error;

  RingSyncStatus get status => _status;
  Object? get error => _error;
  bool get isSyncing => _status == RingSyncStatus.syncing;

  void requestStartupRefresh() {
    if (_startupRequested) return;
    _startupRequested = true;
    requestHealthcareEntryRefresh();
  }

  void requestHealthcareEntryRefresh() {
    final session = _session;
    if (!_active ||
        session == null ||
        session.userDisconnected ||
        session.syncing ||
        session.refreshInFlight) {
      return;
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
    if (!_active || !_pending || session == null) return;
    if (session.userDisconnected ||
        session.syncing ||
        session.refreshInFlight) {
      _pending = false;
      return;
    }
    if (!_foreground || !session.canRefreshHistory) return;
    // Consume before starting. Session notifications can be synchronous.
    _pending = false;
    unawaited(
      session.refreshHistory(force: true).catchError((Object _) {
        // The session publishes failure and the next explicit entry can retry.
      }),
    );
  }

  Future<void> refreshFromUser() async {
    final session = _session;
    if (session == null) return;
    if (session.canRefreshHistory || session.refreshInFlight) _pending = false;
    await session.refreshHistory(userInitiated: true);
  }

  void _onRwfit() {
    final session = _session;
    if (session == null) return;
    if (_lastRecoveryRevision != session.recoveryRevision) {
      _lastRecoveryRevision = session.recoveryRevision;
      requestHealthcareEntryRefresh();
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
