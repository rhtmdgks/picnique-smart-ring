import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:rwfit_ble/rwfit_ble.dart' show RwfitBle;
import 'package:picnique_rosary_healthcare_smartring/services/ring_session_arbiter.dart';

import '../../integrations/rwfit/ring_backend.dart';
import 'rwfit_rosary_counter.dart';

/// Routes a recording to one ring input source and the manual button.
class RosaryTouchController with ChangeNotifier {
  bool _listening = false;
  bool _ringTouchActive = false;

  int tapCount = 0;
  RwfitRosaryCounter? _counter;
  bool _foreground = true;
  bool _ownsSession = false;
  int _lastRwfitCount = 0;
  String _diagnostic = 'LINK WAIT';
  String get diagnostic => _diagnostic;
  String get revision => RwfitBle.rosaryDiagnostics ? 'R6' : 'R5';

  void _report(String stage) {
    if (!_listening || _diagnostic == stage) return;
    _diagnostic = stage;
    debugPrint('[ROSARY $revision] $stage');
    _notify();
  }

  void setForeground(bool value) {
    _foreground = value;
    _onRwfitTouch();
  }

  bool get _accepting =>
      _listening && _foreground && (_acceptRingTap?.call() ?? true);

  bool Function()? _acceptRingTap;
  DateTime? _lastRwfitTapAt;
  void _onRwfitTouch() {
    final counter = _counter;
    if (!_listening || counter == null) return;
    final session = counter.session;
    final arbiter = RingSessionArbiter.instance;
    // A manual recording has no reason to block measurements or sync.
    if (counter.manualOnly) {
      _lastRwfitCount = session.singleTaps;
      _ringTouchActive = false;
      if (_ownsSession) {
        _ownsSession = false;
        arbiter.exitToBackground();
      }
      return;
    }
    if (!_ownsSession &&
        counter.sameRing &&
        _foreground &&
        arbiter.backgroundOpsAllowed) {
      _ownsSession = arbiter.enter(RingSessionMode.rosaryTouch);
    }
    counter.refresh(foreground: _foreground, ownsSession: _ownsSession);
    if (!counter.sameRing) {
      _report(session.connected ? 'MENU WAIT' : 'LINK WAIT');
      if (_ownsSession) {
        _ownsSession = false;
        arbiter.exitToBackground();
      }
    } else if (!_ownsSession || !session.canUseRosaryControl) {
      _report('SDK WAIT');
    }
    _ringTouchActive = counter.active;
    final count = session.singleTaps;
    final tapped = count > _lastRwfitCount;
    _lastRwfitCount = count;
    if (tapped && counter.supported && !counter.waitingForRead) {
      _report('TOUCH SKIP');
    }
    if (tapped &&
        _ownsSession &&
        (counter.waitingForRead || (!counter.supported && _ringTouchActive)) &&
        _accepting) {
      final now = DateTime.now();
      if (_lastRwfitTapAt == null ||
          now.difference(_lastRwfitTapAt!) >=
              const Duration(milliseconds: 250)) {
        _lastRwfitTapAt = now;
        if (counter.waitingForRead) {
          counter.bufferTouch();
        } else {
          counter.selectLegacy();
          increment();
        }
        return;
      }
    }
    _notify();
  }

  bool _disposed = false;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool get isListening => _listening;
  bool get ringTouchActive => _counter?.active ?? _ringTouchActive;

  Future<void> start({Object? ring, bool Function()? acceptRingTap}) async {
    if (_listening) return;
    final session = RingBackend.rwfit;
    final arbiter = RingSessionArbiter.instance;
    _diagnostic = 'LINK WAIT';
    tapCount = 0;
    _acceptRingTap = acceptRingTap;
    _lastRwfitTapAt = null;
    _listening = true;
    _notify();

    if (session != null) {
      _lastRwfitCount = session.singleTaps;
      final counter = _counter = RwfitRosaryCounter(
        session,
        () {
          if (_accepting) {
            increment();
            _report('PUSH OK');
          } else {
            _report('PUSH HIDDEN');
          }
        },
        _report,
        _onRwfitTouch,
      );
      counter.start();
      arbiter.addListener(_onArbiterChanged);
      session.addListener(_onRwfitTouch);
      _onRwfitTouch();
      return;
    }
    // No authoritative RWFit model is available on a legacy backend.
    // Screen controls remain available without opening a sensor stream.
  }

  void _onArbiterChanged() {
    if (RingSessionArbiter.instance.backgroundOpsAllowed) _onRwfitTouch();
  }

  void increment() {
    if (!_listening) return;
    tapCount++;
    _notify();
  }

  Future<void> stop() async {
    if (!_listening) return;
    _listening = false;
    _acceptRingTap = null;
    final owned = _ownsSession;
    _ownsSession = false;
    final counter = _counter;
    if (counter != null) {
      _counter = null;
      RingSessionArbiter.instance.removeListener(_onArbiterChanged);
      counter.session.removeListener(_onRwfitTouch);
      await counter.close();
      _ringTouchActive = false;
      if (owned) RingSessionArbiter.instance.exitToBackground();
      _notify();
      return;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (_listening) unawaited(stop());
    super.dispose();
  }
}
