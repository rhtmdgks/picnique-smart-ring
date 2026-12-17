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
  Timer? _stabilizing;
  Timer? _cooldown;
  bool _reconnectPending = false;
  bool _afterLoss = false;
  bool _retryDue = false;
  bool _failedPull = false;
  bool _periodicRetry = false;
  bool _slowCoverageRetry = false;
  int _retryStep = 0;
  int? _binding;
  bool _running = false;
  // The vendor exposes a whole-history transfer, never poll per metric.
  static const _failureDelays = [3, 8, 20, 45, 120];
  static const _coverageDelays = [30, 90, 300];
  static const _persistentCoverageDelay = Duration(hours: 1);

  void _deferRetry({required bool periodic}) {
    final session = _session;
    if (!_active ||
        session == null ||
        session.userDisconnected ||
        _retry != null) {
      return;
    }
    _periodicRetry = periodic;
    final delays = periodic ? _coverageDelays : _failureDelays;
    final limit = periodic && !session.hasConfiguredHistoryWindow
        ? 1
        : delays.length;
    if (!periodic && _retryStep >= limit) return;
    // Exhausting the quick attempts does not settle a ring's pending history.
    // Keep one low-frequency wake while eligible; never spin on empty replies.
    _slowCoverageRetry = periodic && _retryStep >= limit;
    final delay = _slowCoverageRetry
        ? _persistentCoverageDelay
        : Duration(seconds: delays[_retryStep]);
    RingDiagnostics.instance.note(Observation.historyRetry);
    _retry = Timer(delay, () {
      _retry = null;
      _slowCoverageRetry = false;
      if (!_active || session.userDisconnected) return;
      _retryDue = true;
      _tryAutomaticRefresh();
    });
  }

  void _resetRetry() {
    _retry?.cancel();
    _retry = null;
    _retryDue = false;
    _retryStep = 0;
    _failedPull = false;
    _periodicRetry = false;
    _slowCoverageRetry = false;
  }

  void _cancelBinding() {
    _stabilizing?.cancel();
    _stabilizing = null;
    _cooldown?.cancel();
    _cooldown = null;
    _reconnectPending = false;
    _seenReady = false;
    _afterLoss = false;
    _pending = false;
    _resetRetry();
  }

  void _afterTransfer(int binding, int link, {required bool failed}) {
    final session = _session;
    if (!_active ||
        session == null ||
        session.userDisconnected ||
        binding != session.historyBinding ||
        link != session.historyLinkEpoch) {
      return;
    }
    if (session.pendingPeriodicHistory.isNotEmpty) {
      _deferRetry(periodic: true);
    } else if (failed ||
        (!_periodicRetry &&
            _retryStep > 0 &&
            !session.lastSyncHadVitalSamples)) {
      _deferRetry(periodic: false);
    } else {
      _resetRetry();
    }
  }

  RingSyncStatus _status = RingSyncStatus.idle;
  Object? _error;
  int _historyRevision = 0;
  int get historyRevision => _historyRevision;
  bool _historyPending = false;
  bool get historyPending => _historyPending;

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
    // A deliberate return after a failed pull may consume the first retry.
    // Retain its cost and all link, foreground and arbiter gates.
    if (_failedPull && _retry != null && !_reconnectPending) {
      _failedPull = false;
      _retry?.cancel();
      _retry = null;
      _retryDue = true;
      _tryAutomaticRefresh();
      return;
    }
    _requestRefresh();
  }

  void _requestRefresh() {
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
    // Repeated tab entries must not defeat a scheduled backoff.
    if (_retry != null || _retryDue || _running) return;
    _pending = true;
    _tryAutomaticRefresh();
  }

  void _wakeSlowCoverage() {
    if (!_slowCoverageRetry) return;
    _slowCoverageRetry = false;
    _retry?.cancel();
    _retry = null;
    _retryDue = true;
  }

  void setForeground(bool value) {
    final resumed = value && !_foreground;
    _foreground = value;
    if (value) {
      if (resumed) _wakeSlowCoverage();
      _tryAutomaticRefresh();
    }
  }

  void _tryAutomaticRefresh() {
    final session = _session;
    if (!_active ||
        _running ||
        (!_pending && !_retryDue) ||
        session == null ||
        _retry != null ||
        _stabilizing != null ||
        (_reconnectPending && _cooldown != null) ||
        session.userDisconnected ||
        session.syncing ||
        session.refreshInFlight ||
        !_foreground ||
        !session.historyForeground ||
        !session.canRefreshHistory) {
      return;
    }
    if (_reconnectPending) {
      _reconnectPending = false;
      _cooldown = Timer(const Duration(seconds: 30), () {
        _cooldown = null;
        _tryAutomaticRefresh();
      });
    }
    if (_retryDue) _retryStep++;
    _failedPull = false;
    _retryDue = false;
    _pending = false;
    _running = true;
    final binding = session.historyBinding, link = session.historyLinkEpoch;
    unawaited(
      session
          .refreshHistory(force: true)
          .then<void>(
            (_) {
              _afterTransfer(binding, link, failed: false);
            },
            onError: (Object _, StackTrace _) {
              _afterTransfer(binding, link, failed: true);
            },
          )
          .whenComplete(() {
            _running = false;
            _tryAutomaticRefresh();
          }),
    );
  }

  Future<void> refreshFromUser() async {
    final session = _session;
    if (session == null) return;
    RingDiagnostics.instance.note(Observation.userRefresh);
    if (session.refreshInFlight || !session.canRefreshHistory) {
      return session.refreshHistory(userInitiated: true);
    }
    _pending = false;
    _reconnectPending = false;
    _resetRetry();
    final binding = session.historyBinding, link = session.historyLinkEpoch;
    try {
      await session.refreshHistory(userInitiated: true);
      _afterTransfer(binding, link, failed: false);
    } catch (_) {
      _afterTransfer(binding, link, failed: true);
      _failedPull =
          _retry != null &&
          binding == session.historyBinding &&
          link == session.historyLinkEpoch;
      rethrow;
    }
  }

  void _onRwfit() {
    final session = _session;
    if (session == null) return;
    if (session.userDisconnected ||
        (_binding != null &&
            _binding != 0 &&
            _binding != session.historyBinding)) {
      _cancelBinding();
    }
    _binding = session.historyBinding;
    if (_periodicRetry && session.pendingPeriodicHistory.isEmpty) _resetRetry();
    if (!session.ready) {
      if (_seenReady && !session.userDisconnected) {
        _afterLoss = true;
        _stabilizing?.cancel();
        _stabilizing = null;
      }
      _seenReady = false;
    } else if (!_seenReady && !session.userDisconnected) {
      _seenReady = true;
      if (_afterLoss || session.pendingPeriodicHistory.isNotEmpty) {
        _afterLoss = false;
        _wakeSlowCoverage();
        // One stable window for a burst of menus or consecutive link drops.
        _pending = true;
        _reconnectPending = true;
        _stabilizing = Timer(const Duration(seconds: 3), () {
          _stabilizing = null;
          _tryAutomaticRefresh();
        });
      }
    }
    final next = session.syncing
        ? RingSyncStatus.syncing
        : session.syncError != null
        ? RingSyncStatus.error
        : session.hasSyncedHistory
        ? RingSyncStatus.done
        : RingSyncStatus.idle;
    final pending =
        !session.userDisconnected && session.hasConfiguredHistoryWindow;
    if (_status != next ||
        _historyRevision != session.historyRevision ||
        _historyPending != pending) {
      _historyRevision = session.historyRevision;
      _historyPending = pending;
      _status = next;
      _error = session.syncError;
      notifyListeners();
    }
    _tryAutomaticRefresh();
  }

  @override
  void dispose() {
    _active = false;
    _cancelBinding();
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
