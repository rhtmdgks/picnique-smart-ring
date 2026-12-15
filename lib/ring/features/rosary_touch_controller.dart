import '../../integrations/rwfit/ring_backend.dart';
// Source: colmi_r06_fbp parseRawAccelerometerSensorData + tap logic (BSD-3-Clause)
// Adapted from lib/util/TouchCounter.dart rosary tap debounce

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_auto_measurement_service.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_session_arbiter.dart';

import '../repository/ring_repository.dart';
import 'rwfit_rosary_counter.dart';

/// Routes a recording to one ring input source and the manual button.
class RosaryTouchController with ChangeNotifier {
  static const Duration _tapDebounce = Duration(milliseconds: 400);
  static const double _impactThresholdG = 0.2;

  final RingRepository _repo = RingRepository.instance;

  StreamSubscription<AccelerometerSample>? _accelSub;
  bool _listening = false;
  bool _ringTouchActive = false;
  DateTime? _lastTapAt;

  int tapCount = 0;
  RwfitRosaryCounter? _counter;
  bool _foreground = true;
  bool _ownsSession = false;
  int _lastRwfitCount = 0;
  String _diagnostic = 'LINK WAIT';
  String get diagnostic => _diagnostic;

  void _report(String stage) {
    if (!_listening || _diagnostic == stage) return;
    _diagnostic = stage;
    debugPrint('[ROSARY R3] $stage');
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
    } else if (!counter.supported &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      _report(
        session.capabilities?.raw['isSupportCountControl'] == false
            ? 'LEGACY'
            : 'MENU NO FLAG',
      );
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
      final counter = _counter = RwfitRosaryCounter(session, () {
        if (_accepting) {
          increment();
          _report('PUSH OK');
        } else {
          _report('PUSH HIDDEN');
        }
      }, _report);
      counter.start();
      arbiter.addListener(_onArbiterChanged);
      session.addListener(_onRwfitTouch);
      _onRwfitTouch();
      return;
    }
    _ownsSession =
        arbiter.backgroundOpsAllowed &&
        arbiter.enter(RingSessionMode.rosaryTouch);
    if (!_ownsSession) return;
    await RingAutoMeasurementService.instance.pauseForTouch();

    if (!_repo.isConnected) {
      debugPrint('[ROSARY] ring not connected — screen tap only');
      return;
    }

    try {
      await _repo.rawSensor.enableStream(true);
      _accelSub = _repo.rawSensor.accelerometerStream().listen(_onAccel);
      _ringTouchActive = true;
      debugPrint('[ROSARY] accel touch enabled');
      _notify();
    } catch (e) {
      debugPrint('[ROSARY] accel enable failed: $e');
    }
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
    if (!owned) return;
    await _accelSub?.cancel();
    _accelSub = null;
    _lastTapAt = null;

    if (_ringTouchActive) {
      _ringTouchActive = false;
      try {
        await _repo.rawSensor.enableStream(false);
      } catch (e) {
        debugPrint('[ROSARY] accel disable failed: $e');
      }
    }
    RingSessionArbiter.instance.exitToBackground();
    RingAutoMeasurementService.instance.resumeAfterTouch();
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    if (_listening) unawaited(stop());
    _accelSub?.cancel();
    super.dispose();
  }

  void _onAccel(AccelerometerSample sample) {
    if (!_accepting) return;

    final gX = sample.rawX / 512.0;
    final gY = sample.rawY / 512.0;
    final gZ = sample.rawZ / 512.0;
    final netG = sqrt(gX * gX + gY * gY + gZ * gZ);
    final impact = (netG - 1.0).abs();

    if (impact < _impactThresholdG) return;

    final now = DateTime.now();
    if (_lastTapAt != null && now.difference(_lastTapAt!) < _tapDebounce) {
      return;
    }
    _lastTapAt = now;
    increment();
  }
}
