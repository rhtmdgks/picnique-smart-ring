import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:rwfit_ble/rwfit_ble.dart';

import '../../integrations/rwfit/rwfit_session.dart';

typedef _LiveCount = ({int count, int timestampSec, int? receivedAtMs});

// Each attempt keeps its own release obligation until the SDK callback.
// Closing the screen or starting a later attempt must not transfer ownership.
class _CountRequest {
  _CountRequest(this.epoch);
  final int epoch;
  // Only retained until this link's firmware model has been verified.
  final pending = <_LiveCount>[];
  bool owns = false;
  bool sent = false;
}

/// Converts live notifications from the ring selected at recording start.
/// A firmware total can survive several recording sessions and power cycles.
class RwfitRosaryCounter {
  RwfitRosaryCounter(this.session, this.onTap, this.report, this.onManual)
    : _peer = session.device ?? session.savedDevice;

  final RwfitSession session;
  final VoidCallback onTap;
  final VoidCallback onManual;
  final ValueChanged<String> report;
  final BleDevice? _peer;
  final _sdk = RwfitBle.instance;
  final _subscriptions = <StreamSubscription<dynamic>>[];

  // The SDK requires the preceding callback even if the screen was closed.
  static Future<void>? _commands;
  // A queued recording may observe live taps only on the exact menu whose
  // firmware model was already verified. Link changes replace this object.
  static final _verifiedMenus = Expando<bool>();
  bool _isB = false;
  bool _readingModel = false;
  FunctionMenu? _manualMenu;
  bool get manualOnly =>
      sameRing && identical(_manualMenu, session.capabilities);
  bool get modelVerified =>
      _isB &&
      _requested &&
      sameRing &&
      _foreground &&
      !_closed &&
      _request?.epoch == session.rosaryLinkEpoch;

  void _manualOnly(String reason) {
    _deadline?.cancel();
    _readingModel = false;
    _isB = false;
    _probing = false;
    _checking = false;
    _earlyTouches = 0;
    _earlyNativeCounts = 0;
    _pendingTaps = 0;
    _request = null;
    _manualMenu = session.capabilities;
    report('$reason · MANUAL');
    onManual();
  }

  int _revision = 0;
  bool _foreground = true;
  bool _closed = false;
  _CountRequest? _request;
  bool get _requested => _request != null;
  bool _fallback = false;
  bool _probing = false;
  bool _readSent = false;
  Timer? _deadline;
  bool _passive = false;
  int _earlyTouches = 0;
  int _earlyNativeCounts = 0;
  bool _legacySelected = false;
  void selectLegacy() {
    if (_fallback) _legacySelected = true;
  }

  bool get _advertised =>
      session.capabilities?.raw['isSupportCountControl'] == true;
  bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;
  String get _menu =>
      switch (session.capabilities?.raw['isSupportCountControl']) {
        true => 'M1',
        false => 'M0',
        _ => 'M?',
      };
  void _stage(String value) =>
      report(_isB ? 'SY17B · $_menu · $value' : '$_menu · $value');
  bool get waitingForRead => _probing;
  void bufferTouch() {
    if (_probing) _earlyTouches++;
  }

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
  bool get supported => modelVerified && !_fallback;
  bool get active => modelVerified && (_fallback || _verified);

  void start() {
    // R6 observes at SDK ingress, without routing pushes into the prayer.
    if (RwfitBle.rosaryDiagnostics) return;
    _subscriptions.add(_sdk.onRingCount.listen(_receive, onError: _failed));
    _subscriptions.add(
      _sdk.onCountControl.listen((armed) {
        if (!modelVerified || _legacySelected) return;
        if (!_readSent) {
          if (_passive) {
            _pushArmed = armed;
            _stage(armed ? 'STATUS ON' : 'STATUS OFF');
          }
          return;
        }
        _pushArmed = armed;
        if (!armed) {
          _pendingTaps = 0;
          _earlyNativeCounts = 0;
          if (_acknowledged) _request?.owns = false;
        }
        // A status push is independent of the query callback. It can
        // authorize observation, never a write or release of the SDK queue.
        if (_ios && armed && (_probing || _fallback)) {
          _deadline?.cancel();
          _probing = false;
          _checking = false;
          _earlyTouches = 0;
          _fallback = false;
          _acknowledged = true;
        }
        if (_acknowledged) _confirm(armed, 'STATUS');
      }, onError: _failed),
    );
    _subscriptions.add(
      _sdk.onInvalidRingCount.listen((_) {
        if (modelVerified) report('PUSH FORMAT');
      }, onError: _failed),
    );
  }

  void _confirm(bool armed, String source) {
    _verified = armed;
    if (!armed && source == 'GET') _request?.owns = false;
    _stage(armed ? '$source ON' : '$source OFF');
    final pending = _pendingTaps;
    _pendingTaps = 0;
    for (var i = 0; i < pending && active; i++) {
      onTap();
    }
  }

  void _failed(Object error) {
    if (!_requested) return;
    _stage(_acknowledged ? 'GET ERROR' : 'ARM ERROR');
    if (!_acknowledged) _verified = false;
    _checking = false;
    _pendingTaps = 0;
  }

  void _useLegacy(String reason) {
    _probing = false;
    _fallback = true;
    _checking = false;
    // A valid live item can be observed without control support. Pick
    // exactly one source; a paired touch must not increment a second time.
    if (_earlyNativeCounts > 0 && _pushArmed != false) {
      _pendingTaps = _earlyNativeCounts;
      _observeOnly();
      return;
    }
    _pendingTaps = 0;
    final touches = _earlyTouches;
    _legacySelected = touches > 0;
    _earlyTouches = 0;
    for (var i = 0; i < touches && active; i++) {
      onTap();
    }
    if (_passive) {
      if (!_legacySelected) _stage('PASSIVE');
    } else if (reason == 'TIMEOUT') {
      // Use only an existing battery result from this link. Do not send
      // another BLE request while a Count Control callback is outstanding.
      final power = session.battery == null ? 'BAT ?' : 'BAT OK';
      _stage(_readSent ? 'READ TIMEOUT · $power' : 'QUEUE WAIT · LEGACY');
    } else {
      _stage('READ $reason · LEGACY');
    }
  }

  void _observeOnly() {
    _fallback = false;
    _earlyTouches = 0;
    _confirm(true, 'LIVE');
  }

  void _enqueue(Future<void> Function() run, int revision) {
    final command = (_commands ?? Future<void>.value())
        .then((_) => run())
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

  void refresh({required bool foreground, required bool ownsSession}) {
    _foreground = foreground;
    final wanted =
        !_closed &&
        _foreground &&
        sameRing &&
        ownsSession &&
        session.canUseRosaryControl;
    // A new menu can grant or revoke support during a pending SDK call.
    final changed =
        wanted &&
        ((_passive && _fallback && _advertised && !_legacySelected) ||
            (_readSent && !_advertised));
    if (wanted == _requested && !changed) return;
    final previous = _request;
    final revision = ++_revision;
    _deadline?.cancel();
    _request = null;
    _isB = false;
    _readingModel = false;
    _readSent = false;
    _probing = false;
    _fallback = false;
    _passive = false;
    _earlyTouches = 0;
    _earlyNativeCounts = 0;
    _legacySelected = false;
    _verified = false;
    _checking = false;
    _pendingTaps = 0;
    _acknowledged = false;
    _pushArmed = null;
    _startMs = 0;
    if (previous != null && previous.sent) {
      _enqueue(() async {
        if (previous.owns &&
            _advertised &&
            sameRing &&
            previous.epoch == session.rosaryLinkEpoch) {
          await _sdk.setCountControl(false);
          previous.owns = false;
        }
      }, revision);
    }
    if (!wanted) return;

    final request = _request = _CountRequest(session.rosaryLinkEpoch);
    bool current() =>
        identical(_request, request) &&
        sameRing &&
        request.epoch == session.rosaryLinkEpoch &&
        !_closed &&
        _foreground;
    final menu = session.capabilities!;
    _isB =
        !RwfitBle.rosaryDiagnostics &&
        _commands != null &&
        _verifiedMenus[menu] == true;
    _lastSecond = 0;
    _probing = true;
    // Use native arrival time for live events in this recording even
    // when an older session is still holding the command queue.
    _startMs = DateTime.now().millisecondsSinceEpoch;
    _stage('QUEUE');
    void watch() {
      _deadline?.cancel();
      _deadline = Timer(const Duration(seconds: 5), () {
        if (!current() || !_probing) return;
        if (!_isB) {
          _manualOnly(_readingModel ? 'MODEL TIMEOUT' : 'MODEL QUEUE');
        } else {
          _useLegacy('TIMEOUT');
        }
      });
    }

    // Neither the queue deadline nor the read deadline releases the SDK.
    watch();
    _enqueue(() async {
      if (!current() || !_probing) return;
      if (!_isB) {
        _verifiedMenus[menu] = null;
        _readingModel = true;
        _stage('MODEL');
        watch();
        final FirmwareInfo info;
        try {
          info = await _sdk.getFirmwareVersion();
        } catch (_) {
          if (current() && _probing) _manualOnly('MODEL ERROR');
          return;
        }
        if (!current() || !_probing) return;
        _readingModel = false;
        // deviceClazz is the SDK hardware model, never the advertised
        // name, firmware version, customer alias, or a capability flag.
        final model = info.deviceClazz.trim().toUpperCase();
        if (RwfitBle.rosaryDiagnostics) {
          final known = RegExp(r'^SY-?17-?([AB])$').firstMatch(model);
          final label = known == null ? 'MODEL ?' : 'SY17${known[1]}';
          _manualOnly('$label · $_menu · OBSERVE');
          return;
        }
        if (!RegExp(r'^SY-?17-?B$').hasMatch(model)) {
          _manualOnly(
            RegExp(r'^SY-?17-?A$').hasMatch(model) ? 'SY17A' : 'MODEL ?',
          );
          return;
        }
        _isB = true;
        _verifiedMenus[menu] = true;
        if (kDebugMode &&
            RegExp(r'^\d{1,3}\.\d{1,3}\.\d{1,3}$').hasMatch(info.deviceNo)) {
          debugPrint('[ROSARY R5] SY17B · $_menu · FW ${info.deviceNo}');
        }
      }
      // Both SDKs require the function-menu bit for Count Control. An
      // unsolicited live item is independent of permission to send commands.
      if (!_advertised) {
        _deadline?.cancel();
        _passive = true;
        for (final event in request.pending) {
          _receive(event);
        }
        request.pending.clear();
        if (_probing) _useLegacy('UNAVAILABLE');
        return;
      }
      _readSent = true;
      _stage('READ');
      watch();
      _checking = true;
      for (final event in request.pending) {
        _receive(event);
      }
      request.pending.clear();
      final bool alreadyOn;
      try {
        alreadyOn = await _sdk.getCountControl();
      } catch (error) {
        if (!current()) return;
        if (!_probing) {
          if (_fallback && !_legacySelected && _pushArmed == null) {
            _stage(
              error is RwfitException ? 'LATE ERR ${error.code}' : 'LATE ERROR',
            );
          }
          return;
        }
        _deadline?.cancel();
        _useLegacy(error is RwfitException ? 'ERR ${error.code}' : 'INVALID');
        return;
      }
      if (!current()) return;
      if (!_probing) {
        if (_fallback && !_legacySelected && _pushArmed == null) {
          _stage(alreadyOn ? 'LATE ON' : 'LATE OFF · LEGACY');
        }
        return;
      }
      _deadline?.cancel();
      _probing = false;
      _earlyTouches = 0;
      if (alreadyOn || _pushArmed == true) {
        _acknowledged = true;
        _checking = false;
        _confirm(
          _pushArmed ?? alreadyOn,
          _pushArmed == null ? 'READ' : 'STATUS',
        );
        return;
      }
      // Only a successful OFF read grants permission to attempt a change.
      // An observation from before OFF cannot become a new recording tap.
      _pendingTaps = 0;
      _pushArmed = null;
      _startMs = DateTime.now().millisecondsSinceEpoch;
      request.sent = true;
      _stage('READ OFF · ARM');
      await _sdk.setCountControl(true);
      request.owns = true;
      if (!current()) return;
      _acknowledged = true;
      _stage('ARM OK · GET');
      if (_pushArmed != null) _confirm(_pushArmed!, 'STATUS');
      _pushArmed = null;
      final armed = await _sdk.getCountControl();
      if (!current()) return;
      _checking = false;
      if (_pushArmed == null) _confirm(armed, 'GET');
    }, revision);
  }

  void _receive(_LiveCount event) {
    if (!modelVerified) {
      final request = _request;
      if (_probing &&
          _foreground &&
          sameRing &&
          request != null &&
          request.epoch == session.rosaryLinkEpoch &&
          request.pending.length < 64) {
        request.pending.add(event);
      }
      return;
    }
    final nativeLive =
        (!_ios || event.receivedAtMs != null || _passive) &&
        _startMs > 0 &&
        event.timestampSec > 0 &&
        event.count > 0;
    final observe =
        (_fallback || (_probing && !_readSent)) &&
        !_legacySelected &&
        nativeLive;
    if (!_requested ||
        !_foreground ||
        !sameRing ||
        (!observe && (!_verified && !_checking)) ||
        _pushArmed == false ||
        event.count < 0) {
      if (!_fallback) report('PUSH INACTIVE');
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
    if (observe) {
      _deadline?.cancel();
      _probing = false;
      _observeOnly();
    }
    if (!_verified) {
      if (_probing && nativeLive) _earlyNativeCounts++;
      report('PUSH WAIT');
      _pendingTaps++;
    } else {
      onTap();
    }
  }

  Future<void> close() async {
    final waitForRelease = _request?.sent == true;
    _closed = true;
    refresh(foreground: false, ownsSession: false);
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    // Do not block manual saving if the ring vanished during an SDK command.
    // The queue still waits for its callback before issuing another command.
    if (waitForRelease) {
      await _commands?.timeout(const Duration(seconds: 3), onTimeout: () {});
    }
  }
}
