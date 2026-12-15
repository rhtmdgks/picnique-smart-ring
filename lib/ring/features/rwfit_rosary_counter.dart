import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:rwfit_ble/rwfit_ble.dart';

import '../../integrations/rwfit/rwfit_session.dart';

/// Converts live notifications from the ring selected at recording start.
/// A firmware total can survive several recording sessions and power cycles.
class RwfitRosaryCounter {
  RwfitRosaryCounter(this.session, this.onTap, this.report)
    : _peer = session.device ?? session.savedDevice;

  final RwfitSession session;
  final VoidCallback onTap;
  final ValueChanged<String> report;
  final BleDevice? _peer;
  final _sdk = RwfitBle.instance;
  final _subscriptions = <StreamSubscription<dynamic>>[];

  // The SDK requires the preceding callback even if the screen was closed.
  static Future<void>? _commands;
  int _revision = 0;
  bool _foreground = true;
  bool _closed = false;
  bool _requested = false;
  bool _verified = false;
  bool _checking = false;
  int _pendingTaps = 0;
  bool _acknowledged = false;
  bool? _pushArmed;
  int? _lastCount;
  int _lastSecond = 0;
  int _startMs = 0;

  bool get sameRing =>
      _peer != null && session.isReadyFor(_peer) && !session.userDisconnected;
  bool get supported =>
      session.capabilities?.raw['isSupportCountControl'] == true;
  bool get active =>
      sameRing && _foreground && !_closed && (!supported || _verified);

  void start() {
    _subscriptions.add(_sdk.onRingCount.listen(_receive, onError: _failed));
    _subscriptions.add(
      _sdk.onCountControl.listen((armed) {
        if (!_requested || !sameRing || _startMs == 0) return;
        _pushArmed = armed;
        if (!armed) _pendingTaps = 0;
        if (_acknowledged) _confirm(armed, 'STATUS');
      }, onError: _failed),
    );
    _subscriptions.add(
      _sdk.onInvalidRingCount.listen((_) {
        if (_requested) report('PUSH FORMAT');
      }, onError: _failed),
    );
  }

  void _confirm(bool armed, String source) {
    _verified = armed;
    report(armed ? '$source ON' : '$source OFF');
    final pending = _pendingTaps;
    _pendingTaps = 0;
    for (var i = 0; i < pending && active; i++) {
      onTap();
    }
  }

  void _failed(Object error) {
    if (!_requested) return;
    report(_acknowledged ? 'GET ERROR' : 'ARM ERROR');
    if (!_acknowledged) _verified = false;
    _checking = false;
    _pendingTaps = 0;
  }

  void refresh({required bool foreground, required bool ownsSession}) {
    _foreground = foreground;
    final wanted =
        !_closed &&
        _foreground &&
        sameRing &&
        supported &&
        ownsSession &&
        session.canUseRosaryControl;
    if (wanted == _requested) return;
    _requested = wanted;
    _verified = false;
    _checking = false;
    _pendingTaps = 0;
    _acknowledged = false;
    _pushArmed = null;
    _startMs = 0;
    final revision = ++_revision;
    if (wanted) {
      _lastSecond = 0;
      report('ARM WAIT');
    }
    final epoch = session.rosaryLinkEpoch;
    if (!sameRing || !supported) return;
    bool sameLink() => sameRing && session.rosaryLinkEpoch == epoch;
    final command = (_commands ?? Future<void>.value())
        .then((_) async {
          if (!sameLink() || (wanted && revision != _revision)) return;
          if (wanted) {
            _startMs = DateTime.now().millisecondsSinceEpoch;
            _checking = true;
            report('ARM SENT');
          }
          await _sdk.setCountControl(wanted);
          if (!wanted || revision != _revision || !sameLink()) return;
          _acknowledged = true;
          report('ARM OK · GET');
          if (_pushArmed != null) _confirm(_pushArmed!, 'STATUS');
          // The query supersedes earlier status. A new push while the
          // query is in flight supersedes its potentially stale response.
          _pushArmed = null;
          final armed = await _sdk.getCountControl();
          if (revision != _revision || !sameLink()) return;
          _checking = false;
          if (_pushArmed == null) _confirm(armed, 'GET');
        })
        .catchError((Object error) {
          if (revision == _revision) _failed(error);
        });
    _commands = command;
    unawaited(
      command.whenComplete(() {
        if (identical(_commands, command)) _commands = null;
      }),
    );
  }

  void _receive(({int count, int timestampSec, int? receivedAtMs}) event) {
    if (!_requested ||
        !_foreground ||
        !sameRing ||
        !supported ||
        (!_verified && !_checking) ||
        _pushArmed == false ||
        event.count < 0) {
      report('PUSH INACTIVE');
      return;
    }
    // iOS timestamps live notifications at native ingress. A ring's RTC may
    // drift or reset, so only compare it with events from the same link.
    final received = event.receivedAtMs;
    final stale = received != null
        ? received < _startMs
        : event.timestampSec < _startMs ~/ 1000;
    if (stale || event.timestampSec < _lastSecond) {
      report('PUSH STALE');
      return;
    }
    // A live item represents one tap, even if the previous total is unknown.
    // Never replay a gap or apply the initial cumulative value to the prayer.
    if (event.count == _lastCount) {
      report('PUSH DUP');
      return;
    }
    final previous = _lastCount;
    if (previous != null &&
        event.count < previous &&
        event.count != 0 &&
        event.timestampSec == _lastSecond) {
      report('PUSH ORDER');
      return;
    }
    _lastSecond = event.timestampSec;
    _lastCount = event.count;
    if (event.count == 0) {
      report('PUSH RESET');
      return;
    }
    if (!_verified) {
      report('PUSH WAIT');
      _pendingTaps++;
    } else {
      onTap();
    }
  }

  Future<void> close() async {
    _closed = true;
    refresh(foreground: false, ownsSession: false);
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    // Do not block manual saving if the ring vanished during an SDK command.
    // The queue still waits for its callback before issuing another command.
    await _commands?.timeout(const Duration(seconds: 3), onTimeout: () {});
  }
}
