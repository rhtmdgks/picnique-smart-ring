import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:rwfit_ble/rwfit_ble.dart';

import '../../integrations/rwfit/rwfit_session.dart';

/// Converts live notifications from the ring selected at recording start.
/// A firmware total can survive several recording sessions and power cycles.
class RwfitRosaryCounter {
  RwfitRosaryCounter(this.session, this.onTap) : _peer = session.device;

  final RwfitSession session;
  final VoidCallback onTap;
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
  bool _disarmed = false;
  int? _lastCount;
  int _lastSecond = 0;
  int _startSecond = 0;

  bool get sameRing =>
      _peer != null && session.isReadyFor(_peer) && !session.userDisconnected;
  bool get supported =>
      session.capabilities?.raw['isSupportCountControl'] == true;
  bool get active =>
      sameRing &&
      _foreground &&
      !_closed &&
      (!supported || (_verified && !_disarmed));

  void start() {
    _subscriptions.add(_sdk.onRingCount.listen(_receive, onError: _failed));
    _subscriptions.add(
      _sdk.onCountControl.listen((armed) {
        if (!_requested || !sameRing) return;
        _disarmed = !armed;
        if (!armed) _pendingTaps = 0;
      }, onError: _failed),
    );
    refresh();
  }

  void _failed(Object error) {
    _verified = false;
    _checking = false;
    _pendingTaps = 0;
  }

  void setForeground(bool value) {
    _foreground = value;
    refresh();
  }

  void refresh() {
    final wanted =
        !_closed &&
        _foreground &&
        sameRing &&
        supported &&
        session.canUseRosaryControl;
    if (wanted == _requested) return;
    _requested = wanted;
    _verified = false;
    _checking = false;
    _pendingTaps = 0;
    _disarmed = false;
    final revision = ++_revision;
    if (wanted) _startSecond = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final epoch = session.rosaryLinkEpoch;
    if (!sameRing || !supported) return;
    bool sameLink() => sameRing && session.rosaryLinkEpoch == epoch;
    final command = (_commands ?? Future<void>.value())
        .then((_) async {
          if (!sameLink() || (wanted && revision != _revision)) return;
          await _sdk.setCountControl(wanted);
          if (!wanted || revision != _revision || !sameLink()) return;
          _checking = true;
          final armed = await _sdk.getCountControl();
          if (revision != _revision || !sameLink()) return;
          _checking = false;
          _verified = armed;
          final pending = _pendingTaps;
          _pendingTaps = 0;
          for (var i = 0; i < pending && active; i++) {
            onTap();
          }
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

  void _receive(({int count, int timestampSec}) event) {
    if (!_requested ||
        !_foreground ||
        !sameRing ||
        !supported ||
        (!_verified && !_checking) ||
        _disarmed ||
        event.count < 0 ||
        event.timestampSec < _startSecond ||
        event.timestampSec < _lastSecond) {
      return;
    }
    // A live item represents one tap, even if the previous total is unknown.
    // Never replay a gap or apply the initial cumulative value to the prayer.
    if (event.count == _lastCount) return;
    final previous = _lastCount;
    if (previous != null &&
        event.count < previous &&
        event.count != 0 &&
        event.timestampSec == _lastSecond) {
      return;
    }
    _lastSecond = event.timestampSec;
    _lastCount = event.count;
    if (event.count == 0) return;
    if (_checking) {
      _pendingTaps++;
    } else {
      onTap();
    }
  }

  Future<void> close() async {
    _closed = true;
    refresh();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    // Do not block manual saving if the ring vanished during an SDK command.
    // The queue still waits for its callback before issuing another command.
    await _commands?.timeout(const Duration(seconds: 3), onTimeout: () {});
  }
}
