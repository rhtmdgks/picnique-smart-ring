import '../../services/ring_diagnostics.dart';
import '../../services/ring_session_arbiter.dart';
import '../../services/battery_notification_service.dart';
import '../../services/ring_charging_status_controller.dart';
import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'rwfit_history_store.dart';
import 'rwfit_ota.dart';
import 'rwfit_ota_catalog.dart';
import 'rwfit_discovery.dart';
import 'periodic_history_recovery.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:rwfit_ble/rwfit_ble.dart';

part 'rwfit_session_ota_port.dart';
part 'rwfit_measurement_after_sync.dart';

/// A manual refresh that has not started. Cached readings remain available.
class RingHistoryRefreshUnavailable implements Exception {
  const RingHistoryRefreshUnavailable(this.message);
  final String message;
}

/// A recent-ring request could not safely pass the previous link's teardown.
class RingReconnectPreparationTimeout implements Exception {
  const RingReconnectPreparationTimeout();
}

class _RingDisconnectBarrier {
  _RingDisconnectBarrier(this.target);
  final BleDevice target;
  final nativeDown = Completer<void>();
  final commandDone = Completer<bool>();
}

/// RWFit-only session. Never shares a BLE connection with the legacy QRing bridge.
/// Contract pinned to the SDK snapshot in Picnique Inc. (be17a8f306e19aa3de2e306c044d94e5d76c691f).
class _ManualMeasurementError extends StateError {
  _ManualMeasurementError(this.reason, String message, {this.sdkCode}) : super(message);
  final ManualFailureReason reason;
  final int? sdkCode;
}

class RwfitSession extends ChangeNotifier {
  RwfitSession({required this.store, OtaCatalog? otaCatalog, OtaJournal? otaJournal}) {
    ota = RwfitOta(_SessionOtaPort(this),
        catalog: otaCatalog ?? const VendorOtaCatalog(), journal: otaJournal);
  }
  late final RwfitOta ota;
  bool _otaOwner = false;
  bool _otaQuarantine = false;
  bool get _otaLocked => _otaOwner || _otaQuarantine;
  final RwfitHistoryStore store;
  BleDevice? savedDevice;
  Future<void> _writes = Future.value();
  Object? _writeError;
  Future<void>? _refreshing;
  String? _activeHistoryRequestId;
  String? _latestHistoryRequest;
  int? _latestHistoryLink;
  final _committedReply = <String>{};
  int _nextHistoryRequest = 0;
  bool get refreshInFlight => _refreshing != null;
  bool _measurementWaitingForHistory = false;
  bool _userDisconnected = false;
  bool get userDisconnected => _userDisconnected;
  bool get canRefreshHistory => ready && !_otaLocked && !_userDisconnected && !busy &&
      !_measurementWaitingForHistory && _batteryReading == null &&
      !_connecting && !_recovering && !scanInProgress && _pickerDepth == 0 &&
      RingSessionArbiter.instance.backgroundOpsAllowed;
  DateTime? _lastRefresh;
  int? _lastRefreshEpoch;
  bool get hasSyncedHistory => _lastRefresh != null;
  final RwfitBle _sdk = RwfitBle.instance;
  final _discovery = RwfitDiscovery();
  Timer? _scanDeadline;
  bool _scanStarting = false;
  int _scanGeneration = 0;
  int _scanCallbacks = 0;
  bool get connecting => _connecting;
  bool scanCompleted = false;
  bool get scanInProgress => _scanStarting || scanning;
  String? scanError;
  int _pickerDepth = 0;

  void enterPicker() {
    _pickerDepth++;
    _stopWaitingForRelease();
    unawaited(_setNativeBackgroundRecovery(false));
    _recoveryTimer?.cancel();
    _recoveryTimer = null;
  }

  void leavePicker() {
    if (_pickerDepth > 0) _pickerDepth--;
    if (_pickerDepth == 0 && !connected) _scheduleRecovery();
    _changed();
  }

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Future<void>? _initializing;
  FunctionMenu? capabilities;
  BleDevice? device;
  ConnectState state = ConnectState.disconnected;
  int? battery;
  Timer? _batteryRefreshTimer;
  Future<void>? _batteryReading;
  Timer? _batteryNotifyTimer;
  final _chargingStatus = RingChargingStatusController();
  String? _chargingLink;
  DateTime? _lastBatteryPushRead;
  String? error;
  bool scanning = false;
  bool busy = false;
  bool syncing = false;
  RingDiagnostics get _log => RingDiagnostics.instance;
  final _observed = <String>{};
  bool get lastSyncHadVitalSamples => _committedReply.isNotEmpty;
  Map<String, HistoryMetricOutcome> _lastHistoryMetrics = const {};
  /// Outcome of the last successful transfer, scoped to the current binding.
  Map<String, HistoryMetricOutcome> get lastHistoryMetrics =>
      Map.unmodifiable(_lastHistoryMetrics);
  String? syncError;
  int _connectionEpoch = 0;
  bool _measureFinished = false;
  Timer? _manualTerminalGrace;
  // iOS may deliver the sample just after the SDK's untyped end signal.
  // Allow it to settle, but do not leave a sample-less measurement spinning.
  static const _manualSampleGrace = Duration(seconds: 12);
  bool _measureArmed = false;
  bool _appForeground = true;
  bool _recoverEnabled = false;
  bool _hadVerifiedLink = false;
  static const _bindingKey = 'rwfit.binding.v1';
  static const _manualDisconnectKey = 'rwfit.binding.manually-disconnected.v1';
  bool _launchRecoveryStarted = false;
  bool _launchRecoveryActive = false;
  bool _recovering = false;
  int _recoveryAttempts = 0;
  Stopwatch? _readyDuration;
  bool _authenticationBlocked = false;
  static const _recoveryDelays = [2, 6, 15, 30, 60];
  final _inboxWrites = <(int, String), Future<bool>>{};
  Future<bool>? _drainingInbox;
  int _historyRevision = 0;
  int get historyRevision => _historyRevision;
  final _periodic = PeriodicHistoryRecovery();
  int _historyBinding = 0;
  int get historyBinding => _historyBinding;
  bool get historyForeground => _appForeground;
  bool get hasConfiguredHistoryWindow => _periodic.hasConfiguredWindow;
  @visibleForTesting
  DateTime Function() historyNow = DateTime.now;
  int get historyLinkEpoch => _connectionEpoch;
  int? _lastRecoveryScheduleLink;
  DateTime? _lastRecoveryScheduleProbe;
  DateTime? _lossBegan;
  String? _coverageRing;

  bool get hasUnfilledKnownPeriodicGap => _periodic.known.isNotEmpty;
  Set<String> get pendingPeriodicHistory => _periodic.pending;

  Future<bool> _checkpoint = Future.value(true);
  String _lastSnapshot = '[]';

  Future<bool> _saveCoverage() {
    final ring = _coverageRing;
    if (ring == null) return Future.value(true);
    final snapshot = jsonEncode([
      ..._periodic.snapshot(),
      if (_lossBegan != null) {'lost': _lossBegan!.microsecondsSinceEpoch},
    ]);
    if (_lastSnapshot == snapshot) return _checkpoint;
    _lastSnapshot = snapshot;
    final binding = _historyBinding;
    return _checkpoint = _checkpoint.then((_) async {
      try {
        await store.saveRecovery(ring, snapshot);
        return true;
      } catch (_) {
        if (binding == _historyBinding && _lastSnapshot == snapshot) _lastSnapshot = '';
        _log.note(Observation.saveFailed);
        return false;
      }
    });
  }

  Future<void> _restoreCoverage(BleDevice saved) async {
    final binding = _historyBinding;
    final ring = identity(saved);
    try {
      final rows = await store.readRecovery(ring.toLowerCase());
      if (binding != _historyBinding || _disposed || rows.isEmpty) return;
      for (final row in rows.whereType<Map>()) {
        if (row['lost'] is int) {
          _lossBegan = DateTime.fromMicrosecondsSinceEpoch(row['lost'] as int, isUtc: true);
        }
      }
      _periodic.restore(rows);
      _lastSnapshot = jsonEncode(rows);
      for (final kind in _periodic.pending) {
        final times = await store.recoveryTimes(ring, kind);
        if (binding != _historyBinding || _disposed) return;
        _periodic.saved(kind, times);
      }
      await _saveCoverage();
    } catch (_) {
      _log.note(Observation.saveFailed);
    }
  }

  void _resetCoverage(String? ring) {
    _lastSnapshot = '[]';
    _historyBinding++;
    _latestHistoryRequest = null;
    _latestHistoryLink = null;
    _committedReply.clear();
    _lastHistoryMetrics = const {};
    _coverageRing = ring;
    _periodic.clear();
    _lossBegan = null;
  }

  void _recordPersistedVitals(String ring, SyncResult batch, int binding) {
    if (!_inboxMetrics.contains(batch.type) || _coverageRing != ring.toLowerCase() ||
        binding != _historyBinding || _disposed || _userDisconnected || _otaLocked) {
      return;
    }
    final known = _periodic.known.contains(batch.type);
    final times = store.vitalSampleTimes(batch);
    _periodic.saved(batch.type, times);
    final request = batch.requestId ?? (batch.batchId == null ? _activeHistoryRequestId : null);
    if (times.isNotEmpty && request != null && request == _latestHistoryRequest &&
        _latestHistoryLink == _connectionEpoch) {
      _committedReply.add(batch.type);
      _periodic.answered(batch.type);
    }
    if (known && !_periodic.pending.contains(batch.type)) {
      _log.note(Observation.historyGapRecovered, kind: batch.type);
    }
  }

  void _noteLoss() {
    if (_lossBegan != null || _userDisconnected || _otaLocked || _coverageRing == null) return;
    _lossBegan = historyNow().toUtc();
    unawaited(_saveCoverage());
  }

  void _recognizeGapAfterReconnect() {
    final lost = _lossBegan;
    _lossBegan = null;
    if (lost == null) return;
    _periodic.reconnect(lost, historyNow().toUtc());
    unawaited(_saveCoverage());
    for (final kind in _periodic.known) {
      _log.note(Observation.historyGapOpen, kind: kind);
    }
    for (final kind in _periodic.unverified) {
      _log.note(Observation.historyGapUnverified, kind: kind);
    }
  }
  Timer? _recoveryTimer;
  bool get recovering => _recovering;
  bool _disposed = false;
  bool _connecting = false;
  _RingDisconnectBarrier? _recentDisconnect;
  bool _preparingRecentConnection = false;
  bool get preparingRecentConnection => _preparingRecentConnection;
  bool _requiresReconnect = false;
  Completer<void>? _readyWaiter;
  Completer<void>? _operation;
  RealtimeMetric? _measurement;
  final List<SyncResult> history = [];
  RealtimeData? latestMeasurement;

  RealtimeData? provisionalMeasurement(RealtimeMetric metric) =>
      _measurement == metric && _measureArmed && ready && _operation?.isCompleted == false
      ? latestMeasurement : null;
  TouchEvent? lastTouch;
  int singleTaps = 0;

  List<BleDevice> get devices => _discovery.devices;
  bool get connected => state == ConnectState.connected;
  bool get ready => connected && capabilities != null && !_requiresReconnect;
  String identity(BleDevice d) => rwfitIdentity(d);
  void _changed() { if (!_disposed) notifyListeners(); }

  bool _differentPeer(BleDevice target, String? uuid, String? mac) {
    if ((target.uuid?.isNotEmpty ?? false) && (uuid?.isNotEmpty ?? false)) {
      return target.uuid!.toLowerCase() != uuid!.toLowerCase();
    }
    return target.mac.isNotEmpty && (mac?.isNotEmpty ?? false) &&
        target.mac.toLowerCase() != mac!.toLowerCase();
  }

  void _invalidateReadyLink() {
    if (capabilities == null) return;
    _noteLoss();
    _connectionEpoch++;
    capabilities = null;
    _clearBatteryLink();
    _changed();
  }

  Future<void> initialize() => _initializing ??= _initialize().catchError((Object e) async {
    for (final subscription in _subscriptions) { await subscription.cancel(); }
    _subscriptions.clear();
    _initializing = null;
    _recordError(e);
    throw e;
  });
  Future<void> _initialize() async {
    _subscriptions.add(_sdk.onScanResult.listen((d) {
      if (!scanning) return;
      _scanCallbacks++;
      if (_discovery.offer(d)) _changed();
    }, onError: _scanStreamError));
    _subscriptions.add(_sdk.onScanFinish.listen((_) {
      if (scanning) {
        debugPrint("[RWFIT_SCAN] finished; callbacks=$_scanCallbacks, visible=${devices.length}");
        _finishScan();
      }
    }, onError: _scanStreamError));
    _subscriptions.add(_sdk.onConnectState.listen((event) {
      final retiring = _recentDisconnect;
      if (retiring != null &&
          event.state == ConnectState.disconnected &&
          !_differentPeer(retiring.target, event.uuid, event.mac)) {
        if (!retiring.nativeDown.isCompleted) retiring.nativeDown.complete();
        if (_userDisconnected && _operation?.isCompleted == false) {
          _operation!.completeError(StateError('Device disconnected'));
        }
      }
      final target = device;
      if (_userDisconnected && (!_connecting || _launchRecoveryActive)) return;
      if (_launchRecoveryStarted && target == null && !_connecting) return;
      if (target != null && _differentPeer(target, event.uuid, event.mac)) {
        if (event.state == ConnectState.connecting || event.state == ConnectState.connected) {
          _invalidateReadyLink();
        }
        return;
      }
      final wasConnected = connected;
      // A physical BLE connection does not mean the relaunched SDK can use it.
      if (_launchRecoveryActive && !ready && event.state == ConnectState.connected) return;
      state = event.state;
      _log.note(switch(state) {
        ConnectState.connected => Observation.connected,
        ConnectState.disconnected => Observation.disconnected,
        ConnectState.connecting => Observation.connecting,
        ConnectState.failed => Observation.linkFailed,
      });
      if (state == ConnectState.disconnected) {
        if (event.reason == 'authFailed') {
          _authenticationBlocked = true;
          _recoveryTimer?.cancel();
          _recoveryTimer = null;
          _log.note(Observation.sdkAuthenticationFailed);
        } else {
          _log.note(event.reason == 'sdkManual'
              ? Observation.sdkManualDisconnect : Observation.sdkDisconnectUnknown);
        }
      }
      if (state == ConnectState.disconnected || state == ConnectState.failed) {
        _log.note(Observation.unobserved);
      }
      debugPrint('[RWFIT_LINK] native state=${state.name}; operation=${_measurement?.name ?? (syncing ? "history" : "none")}');
      if (state == ConnectState.connecting && capabilities != null) {
        // Some native reconnects report connecting without first reporting a loss.
        _invalidateReadyLink();
        return;
      }
      if (state == ConnectState.failed || state == ConnectState.disconnected) {
        _connectionEpoch++;
        capabilities = null;
        _clearBatteryLink();
        final failure = StateError(event.reason ?? 'Device disconnected');
        if (_readyWaiter?.isCompleted == false) _readyWaiter!.completeError(failure);
        if (_operation?.isCompleted == false) _operation!.completeError(failure);
        if (wasConnected) {
          // A brief menu between drops must not replenish the retry budget.
          if ((_readyDuration?.elapsed ?? Duration.zero) >= const Duration(seconds: 30)) {
            _recoveryAttempts = 0;
          }
          _readyDuration = null;
          _noteLoss();
        }
        if (!_connecting) _scheduleRecovery();
      }
      _changed();
    }, onError: _recordError));
    _subscriptions.add(_sdk.onFunctionMenu.listen((menu) {
      if (_userDisconnected && (!_connecting || _launchRecoveryActive)) return;
      final wasReady = ready;
      final current = device;
      if (current == null) return;
      final same = (current.uuid?.isNotEmpty ?? false)
          ? menu.uuid?.toLowerCase() == current.uuid?.toLowerCase()
          : current.mac.isNotEmpty && menu.mac.toLowerCase() == current.mac.toLowerCase();
      if (!same) {
        if (_differentPeer(current, menu.uuid, menu.mac)) _invalidateReadyLink();
        return;
      }
      final ring = identity(current).toLowerCase();
      if (_coverageRing != ring) _resetCoverage(ring);
      capabilities = menu;
      _hadVerifiedLink = true;
      state = ConnectState.connected;
      if (!wasReady) _recognizeGapAfterReconnect();
      _log.note(Observation.menu, ready: ready);
      if (_readyWaiter?.isCompleted == false) _readyWaiter!.complete();
      _changed();
      if (!wasReady) {
        _readyDuration = Stopwatch()..start();
        _authenticationBlocked = false;
        _recoveryTimer?.cancel();
        _recoveryTimer = null;
        if (!_connecting) _scheduleBatteryRefresh();
        if (_appForeground) unawaited(_drainHistoryInbox());
      }
    }, onError: _recordError));
    // The vendor push has no peer identifier. Use it as a refresh hint,
    // never as a reading for whichever ring happens to be connected now.
    _subscriptions.add(_sdk.onBatteryChanged.listen((_) {
      if (_batteryReading != null || !ready || _otaLocked || busy) return;
      if (_appForeground) {
        _scheduleBatteryRefresh();
        return;
      }
      final now = DateTime.now();
      if (_lastBatteryPushRead case final last?) {
        if (now.difference(last) < const Duration(seconds: 5)) return;
      }
      _lastBatteryPushRead = now;
      unawaited(_readBattery(fromVerifiedLinkPush: true));
    }, onError: _recordError));
    _subscriptions.add(_sdk.onTouchEvent.listen((event) {
      if (_otaLocked) return;
      lastTouch = event;
      if (ready && event.action == TouchAction.singleTap) singleTaps++;
      _changed();
    }, onError: _recordError));
    _subscriptions.add(_sdk.onRealtimeData.listen((data) {
      if (!_measureArmed || _measurement == null || _operation?.isCompleted != false) return;
      final expected = _manualType(_measurement);
      if (data.type != expected || !data.value.isFinite || data.value <= 0 ||
          ((data.type == HealthType.bloodOxy || data.type == HealthType.pressure) && data.value > 100)) {
        return;
      }
      if (latestMeasurement == null) {
        _log.note(Observation.manualSample, kind: _measurement?.name, manual: true);
      }
      latestMeasurement = data;
      if (_measureFinished) {
        _manualTerminalGrace?.cancel();
        _operation!.complete();
      }
      _changed();
    }, onError: _recordError));
    _subscriptions.add(_sdk.onRealtimeMeasureStarted.listen((type) {
      if (!_measureArmed || _measurement == null ||
          _operation?.isCompleted != false || type != _manualType(_measurement)) return;
      _log.note(Observation.manualDeviceStarted, kind: _measurement?.name, manual: true);
    }, onError: _recordError));
    _subscriptions.add(_sdk.onRealtimeMeasureComplete.listen((result) {
      if (!_measureArmed || _measurement == null || _operation?.isCompleted != false) return;
      if (result.type != null && result.type != _manualType(_measurement)) return;
      // The error terminal must be observed even if it arrives before a first
      // sample. Previously only a successful terminal or NotWorn was logged.
      _log.note(Observation.manualSdkTerminal, kind: _measurement?.name,
          manual: true, sdkSuccess: result.reportedSuccess,
          typedMetric: result.type != null,
          sdkCode: result.reportedCode);
      if (!result.isSuccess) {
        if (result.linkUnavailable) {
          // Preserve uncertainty in this interval, then use the existing
          // bounded saved-ring recovery after the measurement lock is free.
          _noteLoss();
          _requiresReconnect = true;
        }
        if (result.notWorn) {
          _log.note(Observation.manualNotWorn, kind: _measurement?.name, manual: true);
        }
        _operation!.completeError(_ManualMeasurementError(
            result.notWorn ? ManualFailureReason.sdkNotWorn
                : result.linkUnavailable ? ManualFailureReason.linkChanged
                : ManualFailureReason.sdkTerminalFailure,
            result.notWorn
            ? '스마트링이 착용되지 않은 것으로 감지했어요. 링을 다시 맞춰 끼우고 측정해 주세요.'
            : result.reportedCode != null
                ? '스마트링이 측정을 종료했지만 완료하지 못했습니다 (SDK ${result.reportedCode}).'
                : '스마트링이 측정을 종료했지만 완료하지 못했습니다.',
            sdkCode: result.reportedCode));
        _changed();
        return;
      }
      _log.note(Observation.manualTerminal, kind: _measurement?.name, manual: true);
      _measureFinished = true;
      // Even a successful SDK status cannot replace a valid sample.
      if (latestMeasurement != null) {
        _operation!.complete();
        _changed();
      } else if (defaultTargetPlatform == TargetPlatform.iOS &&
          _manualTerminalGrace == null) {
        final operation = _operation;
        final epoch = _connectionEpoch;
        _manualTerminalGrace = Timer(_manualSampleGrace, () {
          _manualTerminalGrace = null;
          if (!_measureArmed || !identical(operation, _operation) ||
              epoch != _connectionEpoch || operation?.isCompleted != false) {
            return;
          }
          _log.note(Observation.manualEndedWithoutSample,
              kind: _measurement?.name, manual: true);
          operation!.completeError(_ManualMeasurementError(
              ManualFailureReason.terminalWithoutSample,
              '스마트링이 측정을 종료했지만 측정값을 보내지 않았어요. 착용 상태를 확인한 뒤 다시 측정해 주세요.'));
        });
      }
    }, onError: _recordError));
    _subscriptions.add(_sdk.onSyncResult.listen((result) {
      final active = syncing && _operation?.isCompleted == false;
      final id = device == null ? '' : identity(device!);
      final source = result.sourceRing;
      final tagged = source != null && result.batchId != null;
      if (tagged) {
        final queued = _storeInboxBatch(result);
        if (active && result.requestId != null && result.requestId == _activeHistoryRequestId &&
            source.toLowerCase() == id.toLowerCase() && queued != null) {
          final kind = RingDiagnostics.metric(result.type);
          if (store.observeResponse(result) > 0) _observed.add(kind);
          _writes = Future.wait<void>([_writes, queued.then<void>((ok) {
            if (!ok) _writeError = StateError('History batch commit or acknowledgement failed');
          })]).then((_) {});
          history.add(result);
        }
        return;
      }
      if (!active || _userDisconnected || _otaLocked || source != null ||
          (result.requestId != null && result.requestId != _activeHistoryRequestId)) {
        _log.note(Observation.ignoredResponse, kind: result.type, records: result.data.length);
        return;
      }
      final kind = RingDiagnostics.metric(result.type);
      if (_log.enabled || RingDiagnostics.metrics.contains(kind)) {
        final count = store.observeResponse(result);
        if (count > 0) _observed.add(kind);
      }
      if (id.isEmpty) { _recordError(StateError('Missing device identity')); return; }
      final binding = _historyBinding;
      final link = _connectionEpoch;
      _writes = _writes.then((_) async {
        if (binding != _historyBinding || link != _connectionEpoch || _userDisconnected || _otaLocked) return;
        await store.save(id, result);
        if (link == _connectionEpoch) {
          _recordPersistedVitals(id, result, binding);
          await _saveCoverage();
        }
      }).catchError((Object e) {
        _log.note(Observation.saveFailed, kind: result.type);
        _writeError = e;
        _recordError(e);
      });
      history.add(result);
      _changed();
    }, onError: _recordError));
    _subscriptions.add(_sdk.onSyncFinishWithRequest.listen((requestId) {
      if (syncing && _operation?.isCompleted == false &&
          (requestId == null || requestId == _activeHistoryRequestId)) {
        _log.note(Observation.historyFinish);
        _operation!.complete();
      }
    }, onError: _recordError));
    _subscriptions.add(_sdk.onSyncError.listen((failure) {
      final requestId = failure['requestId'];
      if (syncing && _operation?.isCompleted == false &&
          (requestId == null || requestId == _activeHistoryRequestId)) {
        _log.note(Observation.historyError);
        _operation!.completeError(StateError('History synchronization failed: $failure'));
      }
    }, onError: _recordError));
    try {
      await _sdk.init(suppressAutoReconnect: _userDisconnected || savedDevice == null);
    } catch (e) {
      _recordError(e);
      rethrow;
    }
  }
  void _recordError(Object e) { error = e.toString(); _changed(); }

  void _scanStreamError(Object failure) {
    if (!scanning) return;
    _scanStarting = true;
    scanError = '스마트링 검색을 시작하지 못했어요. 블루투스 상태를 확인해 주세요.';
    _finishScan(completed: false);
    unawaited(_sdk.stopScan().catchError((Object _) {}).whenComplete(() {
      _scanStarting = false;
      _changed();
    }));
  }

  void _finishScan({bool completed = true}) {
    _scanDeadline?.cancel();
    _scanDeadline = null;
    scanning = false;
    scanCompleted = completed;
    _changed();
  }

  Future<void> _ensureScanPermissions() async {
    if (!Platform.isAndroid) return;
    final api = await const MethodChannel('picnique/backend')
        .invokeMethod<int>('androidSdkInt');
    if (api == null) throw StateError('Android Bluetooth 권한 유형을 확인할 수 없습니다.');
    if (api < 31) {
      if (!(await Permission.locationWhenInUse.request()).isGranted) {
        throw StateError('스마트링 검색을 위해 위치 권한을 허용해 주세요.');
      }
      return;
    }
    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
    ].request();
    if (statuses.values.any((status) => !status.isGranted)) {
      throw StateError('설정에서 앱의 주변 기기 권한을 허용해 주세요.');
    }
  }

  Future<void> _waitForIosBluetooth(int generation) async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    const channel = MethodChannel('picnique/backend');
    final clock = Stopwatch()..start();
    while (clock.elapsed < const Duration(seconds: 10)) {
      if (_disposed || generation != _scanGeneration) return;
      final state = await channel
          .invokeMethod<String>('rwfitBluetoothState')
          .timeout(const Duration(seconds: 2));
      if (state == 'on') return;
      if (state == 'off') throw StateError('블루투스를 켠 뒤 다시 검색해 주세요.');
      if (state == 'unauthorized') {
        throw StateError('설정에서 이 앱의 블루투스 권한을 허용해 주세요.');
      }
      if (state == 'unsupported') {
        throw StateError('이 기기는 블루투스 스마트링 연결을 지원하지 않습니다.');
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    throw StateError('블루투스가 준비되지 않았습니다. 다시 검색해 주세요.');
  }

  Future<void> stopDiscovery() async {
    _scanGeneration++;
    if (!scanning) return;
    _finishScan(completed: false);
    await _sdk.stopScan();
  }

  Future<void> scan() async {
    if (_scanStarting || scanning) return;
    if (_otaLocked || busy || _connecting || _recovering || connected) {
      throw StateError('스마트링 연결을 확인하거나 다른 작업이 끝난 뒤 다시 시도해 주세요.');
    }
    _scanStarting = true;
    final generation = ++_scanGeneration;
    _scanCallbacks = 0;
    error = null;
    scanError = null;
    scanCompleted = false;
    _discovery.clear();
    _changed();
    try {
      await _ensureScanPermissions();
      await initialize();
      if (generation != _scanGeneration) return;
      await _waitForIosBluetooth(generation);
      if (_otaLocked || _disposed || _connecting || busy || generation != _scanGeneration) return;
      scanning = true;
      _changed();
      await _sdk.startScan();
      debugPrint('[RWFIT_SCAN] SDK start acknowledged');
      if (scanning && !_disposed && generation == _scanGeneration) {
        // SDK normally sends scanFinish at ten seconds. Bound the UI if the
        // callback is lost, but do not let a second scan overlap cleanup.
        _scanDeadline = Timer(const Duration(seconds: 13), () async {
          _scanStarting = true;
          scanning = false; // ignore a finish event caused by our forced stop
          try {
            await _sdk.stopScan();
          } catch (e) {
            _recordError(e);
          } finally {
            _scanStarting = false;
            if (generation == _scanGeneration) {
              debugPrint("[RWFIT_SCAN] fallback stop; callbacks=$_scanCallbacks, visible=${devices.length}");
              scanError = '스마트링 검색이 끝났는지 확인하지 못했어요. 다시 탐색해 주세요.';
              _finishScan(completed: false);
            }
          }
        });
      }
    } catch (e) {
      if (generation != _scanGeneration) return;
      scanError = e is StateError ? e.message :
        '스마트링 검색을 시작하지 못했어요. 블루투스 상태를 확인해 주세요.';
      _finishScan(completed: false);
      _recordError(e);
      rethrow;
    } finally {
      _scanStarting = false;
      _changed();
    }
  }

  Future<void> _setNativeBackgroundRecovery(bool enabled) async {
    if (_initializing == null) return;
    final saved = savedDevice;
    final allowed = enabled && !_authenticationBlocked && saved != null && !_disposed && !_userDisconnected &&
        !_otaLocked && _pickerDepth == 0 && _recoverEnabled &&
        RingSessionArbiter.instance.backgroundOpsAllowed;
    try {
      await _sdk.setBackgroundRecovery(allowed, allowed ? saved : null);
    } catch (_) {
      // Older/unsupported transports stay on the bounded foreground fallback.
    }
  }

  static const _inboxMetrics = {'hr', 'bo', 'pressure'};
  static const _inboxTypes = {'step', 'sleep', 'hr', 'bo', 'pressure', 'hrv', 'bp', 'bloodSugar', 'temp', 'muslimCount'};

  Future<bool>? _storeInboxBatch(SyncResult batch) {
    final source = batch.sourceRing;
    final batchId = batch.batchId;
    final owner = savedDevice ?? device;
    if (_disposed || _userDisconnected || _otaLocked || owner == null ||
        !_inboxTypes.contains(batch.type) || source == null || source.isEmpty ||
        batchId == null || batchId.isEmpty ||
        (device != null && source.toLowerCase() != identity(device!).toLowerCase()) ||
        source.toLowerCase() != identity(owner).toLowerCase()) {
      return null;
    }
    final id = identity(owner);
    final binding = _historyBinding;
    final key = (binding, batchId);
    // A live result may race a replay of exactly the same native batch.
    // Both owners must wait for the same commit, even after syncFinish.
    return _inboxWrites.putIfAbsent(key, () async {
      try {
        // Validation and two existing deduplication layers run in the store.
        final vital = _inboxMetrics.contains(batch.type);
        final count = vital ? store.vitalSampleTimes(batch).length : batch.data.length;
        if (count > 0) {
          await store.save(id, batch);
          if (binding != _historyBinding || _disposed || _userDisconnected || _otaLocked) return false;
          _recordPersistedVitals(id, batch, binding);
          if (!await _saveCoverage() || binding != _historyBinding ||
              _disposed || _userDisconnected || _otaLocked) {
            return false;
          }
          _historyRevision++;
          _log.note(Observation.bufferedHistorySaved, kind: batch.type, records: count);
          _changed();
        } else {
          _log.note(Observation.bufferedHistoryRejected, kind: batch.type);
        }
        await _sdk.acknowledgeHistoryBatch(batchId);
        return true;
      } catch (e) {
        _log.note(Observation.saveFailed, kind: batch.type);
        if (binding == _historyBinding && !_disposed) _recordError(e);
        return false;
      } finally {
        _inboxWrites.remove(key);
      }
    });
  }

  Future<bool> _drainHistoryInbox() {
    if (_disposed || _userDisconnected || _otaLocked || (savedDevice ?? device) == null) {
      return Future.value(true);
    }
    final binding = _historyBinding;
    return _drainingInbox ??= _replayInbox(binding).whenComplete(() => _drainingInbox = null);
  }

  Future<bool> _replayInbox(int binding) async {
    var ok = true;
    try {
      for (final batch in await _sdk.pendingHistoryBatches()) {
        if (binding != _historyBinding || _disposed || _userDisconnected || _otaLocked) return false;
        final queued = _storeInboxBatch(batch);
        if (queued != null && !await queued) ok = false;
      }
    } on MissingPluginException {
      // Older transport without a persistent inbox.
    } catch (_) {
      _log.note(Observation.saveFailed);
      return false;
    }
    return ok;
  }

  void setForeground(bool value) {
    final resumed = value && !_appForeground;
    if (value != _appForeground) {
      _log.note(value ? Observation.foreground : Observation.background, ready: ready, linked: connected);
      if (!value) _log.note(Observation.unobserved);
    }
    _appForeground = value;
    if (!value) {
      _stopWaitingForRelease();
      _recoveryTimer?.cancel();
      _recoveryTimer = null;
      _batteryRefreshTimer?.cancel();
      _batteryRefreshTimer = null;
      unawaited(_setNativeBackgroundRecovery(true));
      if (_measurementWaitingForHistory) _changed();
    } else {
      unawaited(_setNativeBackgroundRecovery(false));
      if (resumed) {
        _recoveryAttempts = 0;
        if (!_hadVerifiedLink && !_launchRecoveryActive) _launchRecoveryStarted = false;
        unawaited(_drainHistoryInbox());
      }
      if (!ready) {
        restoreSavedConnectionOnLaunch();
        _scheduleRecovery();
      } else if (resumed) {
        _scheduleBatteryRefresh();
      }
    }
  }

  void _clearBatteryLink() {
    final chargingLink = _chargingLink;
    _chargingLink = null;
    _lastBatteryPushRead = null;
    if (chargingLink != null) unawaited(_chargingStatus.disconnect(chargingLink));
    _batteryRefreshTimer?.cancel();
    _batteryRefreshTimer = null;
    battery = null;
  }

  void _scheduleBatteryRefresh() {
    if (_disposed || !_appForeground || _userDisconnected || !ready ||
        _batteryRefreshTimer != null || _batteryReading != null) {
      return;
    }
    final link = device;
    final epoch = _connectionEpoch;
    var waits = 0;
    void schedule() {
      // Give foreground sync and a direct user action the first opportunity.
      _batteryRefreshTimer = Timer(const Duration(milliseconds: 500), () {
        _batteryRefreshTimer = null;
        if (_disposed || !_appForeground || _userDisconnected || !ready ||
            epoch != _connectionEpoch || !identical(link, device)) {
          return;
        }
        if (!canRefreshHistory || refreshInFlight) {
          if (++waits < 60) schedule();
          return;
        }
        unawaited(_readBattery());
      });
    }
    schedule();
  }

  Future<void> _readBattery({bool fromVerifiedLinkPush = false}) {
    final existing = _batteryReading;
    if (existing != null) return existing;
    final link = device;
    if (link == null || !ready || (!_appForeground && !fromVerifiedLinkPush) || _userDisconnected) {
      return Future.value();
    }
    final epoch = _connectionEpoch;
    return _batteryReading = Future<void>.microtask(() async {
      try {
        if (_disposed || (!_appForeground && !fromVerifiedLinkPush) || _userDisconnected || !ready ||
            epoch != _connectionEpoch || !identical(link, device)) {
          return;
        }
        final result = await _sdk.readBatteryStatus().timeout(const Duration(seconds: 5));
        final power = result.power;
        if (_disposed || (!_appForeground && !fromVerifiedLinkPush) || _userDisconnected || !ready ||
            epoch != _connectionEpoch || !identical(link, device)) {
          return;
        }
        final oldChargingLink = _chargingLink;
        final chargingLink = oldChargingLink ?? '${identity(link)}:$epoch';
        if (oldChargingLink == null) {
          _chargingLink = chargingLink;
          unawaited(_chargingStatus.attach(chargingLink));
        }
        unawaited(_chargingStatus.observe(link: chargingLink, isCharging: result.charging,
          battery: power, ringName: link.name));
        if (power == null) return;
        battery = power;
        unawaited(BatteryNotificationService.onBatteryLevel(power,
          ring: identity(link), stillConnected: () => !_disposed &&
              ready && !_userDisconnected && epoch == _connectionEpoch &&
              identical(link, device)));
      } catch (_) {
        // A transient failure cannot erase this link's last good value.
      } finally {
        _batteryReading = null;
        // Let a waiting measurement acquire ownership before auto-sync wakes.
        if (!_disposed && !_connecting) {
          _batteryNotifyTimer?.cancel();
          _batteryNotifyTimer = Timer(Duration.zero, () {
            _batteryNotifyTimer = null;
            _changed();
          });
        }
      }
    });
  }

  bool get _canRetryKnownRing =>
      !_otaLocked && !_disposed && !_authenticationBlocked && _appForeground && _recoverEnabled && _hadVerifiedLink &&
      !_userDisconnected && _pickerDepth == 0 && !ready && savedDevice != null;

  bool _recoveryDeferred = false;

  bool get _recoveryBlocked => busy || _connecting || scanInProgress ||
      !RingSessionArbiter.instance.backgroundOpsAllowed;

  void _stopWaitingForRelease() {
    if (!_recoveryDeferred) return;
    _recoveryDeferred = false;
    removeListener(_resumeAfterRelease);
    RingSessionArbiter.instance.removeListener(_resumeAfterRelease);
  }

  void _resumeAfterRelease() {
    if (!_recoveryDeferred || (_canRetryKnownRing && _recoveryBlocked)) return;
    _stopWaitingForRelease();
    _scheduleRecovery();
  }

  void _scheduleRecovery() {
    if (!_canRetryKnownRing || _recovering || _recoveryTimer != null ||
        _recoveryAttempts >= _recoveryDelays.length) {
      return;
    }
    if (_recoveryBlocked) {
      // A long prayer or measurement must not keep waking a polling timer.
      if (!_recoveryDeferred) {
        _recoveryDeferred = true;
        addListener(_resumeAfterRelease);
        RingSessionArbiter.instance.addListener(_resumeAfterRelease);
      }
      return;
    }
    _stopWaitingForRelease();
    final wait = _recoveryDelays[_recoveryAttempts];
    _recoveryTimer = Timer(Duration(seconds: wait), () {
      _recoveryTimer = null;
      if (!_canRetryKnownRing) return;
      if (_recoveryBlocked) {
        _scheduleRecovery();
        return;
      }
      unawaited(_recoverOnce());
    });
  }

  Future<void> _recoverOnce() async {
    final saved = savedDevice;
    if (saved == null || !_canRetryKnownRing || _connecting || busy) return;
    _recoveryAttempts++;
    _recovering = true;
    _changed();
    try {
      // Reinitialize only the saved SDK session. Never issue a disconnect to
      // tear down a link that recovered while we were waiting.
      if (_canRetryKnownRing && identical(saved, savedDevice)) {
        await _connect(saved, reconnect: true, fromColdLaunch: true);
      }
    } catch (e) {
      debugPrint('[RWFIT_LINK] recovery failed: ${e is RwfitException ? e.code : e.runtimeType}');
    } finally {
      _recovering = false;
      _changed();
      if (!ready) _scheduleRecovery();
    }
  }

  bool isReadyFor(BleDevice target) =>
      ready && device != null &&
      identity(device!).isNotEmpty &&
      identity(device!).toLowerCase() == identity(target).toLowerCase();

  Future<void> connect(
    BleDevice target, {
    bool reconnect = false,
    bool fromRecent = false,
    bool Function()? canStart,
    VoidCallback? onReady,
  }) async {
    if (_otaLocked) throw StateError('Firmware update owns this ring');
    if (isReadyFor(target)) {
      onReady?.call();
      return;
    }
    if (_preparingRecentConnection) return;
    final retiring = _recentDisconnect;
    var previousLinkClosed = false;
    if (fromRecent && retiring != null &&
        identity(retiring.target).toLowerCase() == identity(target).toLowerCase()) {
      _preparingRecentConnection = true;
      _changed();
      final watch = Stopwatch()..start();
      const limit = Duration(seconds: 8);
      try {
        final accepted = await retiring.commandDone.future.timeout(limit);
        if (canStart?.call() == false || _disposed) return;
        if (!accepted) throw const RingReconnectPreparationTimeout();
        await retiring.nativeDown.future.timeout(limit - watch.elapsed);
        while (busy || _connecting || _recovering || _scanStarting) {
          if (canStart?.call() == false || _disposed) return;
          if (watch.elapsed >= limit) throw const RingReconnectPreparationTimeout();
          await Future<void>.delayed(const Duration(milliseconds: 60));
        }
        if (!identical(_recentDisconnect, retiring)) return;
        _recentDisconnect = null;
        previousLinkClosed = true;
      } on TimeoutException {
        if (canStart?.call() == false || _disposed) return;
        throw const RingReconnectPreparationTimeout();
      } finally {
        _preparingRecentConnection = false;
        _changed();
      }
    }
    if (canStart?.call() == false || _disposed) return;
    _recoveryAttempts = 0;
    await _connect(
      target,
      reconnect: reconnect,
      previousLinkClosed: previousLinkClosed,
      onReady: onReady,
    );
  }

  Future<void> _connect(
    BleDevice target, {
    required bool reconnect,
    bool fromColdLaunch = false,
    bool previousLinkClosed = false,
    VoidCallback? onReady,
  }) async {
    if (_otaLocked || busy || _connecting || _scanStarting || _disposed) {
      throw StateError('Operation already in progress');
    }
    _connecting = true;
    _recoveryTimer?.cancel();
    _recoveryTimer = null;
    _lastRefresh = null;
    error = null;
    capabilities = null;
    _clearBatteryLink();
    _requiresReconnect = false;
    if (fromColdLaunch) {
      device = target;
      state = ConnectState.connecting;
      _changed();
    }
    void checkColdLaunch() {
      if (fromColdLaunch &&
          (_disposed || _userDisconnected || !_appForeground || _otaLocked || _pickerDepth > 0 ||
              !RingSessionArbiter.instance.backgroundOpsAllowed)) {
        throw StateError('Saved ring recovery was interrupted.');
      }
    }
    try {
      await _batteryReading;
      if (!fromColdLaunch) {
        await _ensureScanPermissions();
      } else if (Platform.isAndroid) {
        final api = await const MethodChannel('picnique/backend')
            .invokeMethod<int>('androidSdkInt').timeout(const Duration(seconds: 3));
        if (api == null ||
            (api >= 31 && !(await Permission.bluetoothConnect.status).isGranted)) {
          throw StateError('Bluetooth permission is unavailable for saved ring recovery.');
        }
      }
      checkColdLaunch();
      if (fromColdLaunch) {
        await initialize().timeout(const Duration(seconds: 10));
        await _waitForIosBluetooth(_scanGeneration);
        checkColdLaunch();
      } else {
        await initialize();
        await _sdk.stopScan();
        _finishScan(completed: false);
      }
      if (!fromColdLaunch && !previousLinkClosed && await _sdk.isConnected()) {
        // Auto-recovery cannot tear down a link that recovered meanwhile.
        if (_recovering) return;
        await _sdk.disconnect();
      }
      device = target;
      final waiter = Completer<void>();
      _readyWaiter = waiter;
      // Attach the failure handler before native callbacks can fire.
      if (!fromColdLaunch || !isReadyFor(target)) {
        final readyFuture = waiter.future.timeout(
          Duration(seconds: fromColdLaunch ? 15 : 45),
        );
        Future<void> start() async {
          if (reconnect) {
            if (defaultTargetPlatform == TargetPlatform.iOS) {
              await _sdk.iosSetBindedStatus(true);
            }
            checkColdLaunch();
            await _sdk.reconnect(target);
          } else {
            await _sdk.connect(target);
          }
        }
        await Future.wait<void>([
          fromColdLaunch ? start().timeout(const Duration(seconds: 10)) : start(),
          readyFuture,
        ], eagerError: true);
      }
      checkColdLaunch();
      final prefs = await SharedPreferences.getInstance();
      if (!isReadyFor(target)) {
        throw StateError('스마트링 연결이 변경되었습니다.');
      }
      if (!fromColdLaunch) {
        if (!reconnect && defaultTargetPlatform == TargetPlatform.iOS) {
          // Only remember an app-selected ring after its own menu confirms
          // the connection. A scan by itself must never create a binding.
          await _sdk.iosSetBindedStatus(true).timeout(const Duration(seconds: 5));
        }
        await prefs.setString(_bindingKey, jsonEncode(target.toMap()));
        await prefs.remove(_manualDisconnectKey);
      }
      checkColdLaunch();
      if (!isReadyFor(target)) {
        throw StateError('스마트링 연결이 변경되었습니다.');
      }
      savedDevice = target;
      _recentDisconnect = null;
      _recoverEnabled = true;
      _userDisconnected = false;
      _changed();
      onReady?.call();
      // Complete the initial read under the pairing owner's lock.
      await _readBattery();
    } catch (e) {
      capabilities = null;
      _requiresReconnect = true;
      if (fromColdLaunch) {
        if (_readyWaiter?.isCompleted == false) _readyWaiter!.complete();
        device = null;
        state = ConnectState.disconnected;
        _clearBatteryLink();
      } else {
        try { await _sdk.disconnect(); } catch (_) {}
      }
      _recordError(e);
      rethrow;
    } finally { _readyWaiter = null; _connecting = false; _changed(); }
  }

  /// Reopen an app-local SDK session, even if the OS still lists the ring.
  void restoreSavedConnectionOnLaunch() {
    final saved = savedDevice;
    if (_launchRecoveryStarted || _disposed || _userDisconnected || _authenticationBlocked ||
        !_appForeground || _otaLocked || ready || _connecting || _recovering ||
        busy || scanInProgress || _pickerDepth > 0 || saved == null ||
        identity(saved).trim().isEmpty) {
      return;
    }
    _launchRecoveryStarted = true;
    _launchRecoveryActive = true;
    unawaited(_connect(saved, reconnect: true, fromColdLaunch: true)
        .catchError((Object e) {
      debugPrint('[RWFIT_LINK] launch recovery failed: ${e.runtimeType}');
    }).whenComplete(() {
      _launchRecoveryActive = false;
      _changed();
      if (!ready) _scheduleRecovery();
    }));
  }

  Future<void> restoreBinding() async {
    await ota.restore();
    final prefs = await SharedPreferences.getInstance();
    _userDisconnected = prefs.getBool(_manualDisconnectKey) ?? false;
    final encoded = prefs.getString(_bindingKey);
    if (encoded != null) {
      try { savedDevice = BleDevice.fromMap(jsonDecode(encoded) as Map); }
      catch (_) { savedDevice = null; }
    }
    _recoverEnabled = savedDevice != null && !_userDisconnected;
    if (_recoverEnabled) {
      // Replay durable records even when no Bluetooth connection is available.
      _resetCoverage(identity(savedDevice!).toLowerCase());
      await _restoreCoverage(savedDevice!);
      await _drainHistoryInbox();
    }
    _changed();
  }
  Future<void> reconnectSaved() async {
    if (_otaLocked) throw StateError('Firmware update owns this ring');
    final saved = savedDevice;
    if (saved == null) throw StateError('저장된 기기가 없습니다.');
    if (ready && device != null &&
        rwfitIdentity(device!).toLowerCase() == rwfitIdentity(saved).toLowerCase()) {
      return;
    }
    // Keep the complete object for native Android reconnect and iOS identity.
    _recoveryAttempts = 0;
    await _connect(saved, reconnect: true);
  }
  Future<void> forgetBinding() async {
    await disconnect();
    if (Platform.isIOS) await _sdk.iosSetBindedStatus(false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_bindingKey);
    savedDevice = null;
    _recentDisconnect = null;
    _changed();
  }
  Future<void> refreshHistory({bool userInitiated = false, bool force = false}) {
    final running = _refreshing;
    if (running != null) {
      _log.note(Observation.joined);
      return running;
    }
    if (!ready || _userDisconnected) {
      _log.note(Observation.blocked, ready: ready, linked: connected);
      return userInitiated
          ? Future.error(const RingHistoryRefreshUnavailable(
              '스마트링이 연결된 뒤 다시 새로고침해 주세요.'))
          : Future.value();
    }
    if (!canRefreshHistory) {
      _log.note(Observation.blocked, ready: ready, linked: connected);
      return userInitiated
          ? Future.error(const RingHistoryRefreshUnavailable(
              '다른 스마트링 작업이 끝난 뒤 다시 새로고침해 주세요.'))
          : Future.value();
    }
    final epoch = _connectionEpoch;
    final last = _lastRefresh;
    if (!force && !userInitiated && _lastRefreshEpoch == epoch &&
        last != null && DateTime.now().difference(last).inSeconds < 30) {
      return Future.value();
    }
    return _refreshing = syncHistory()
        .then((_) {
          _lastRefresh = DateTime.now();
          _lastRefreshEpoch = epoch;
        })
        .whenComplete(() {
          _refreshing = null;
          _changed();
        });
  }
  // Refreshing vital history must not depend on opening the settings screen.
  // Probe only unverified gaps on the same ready link, with strictly read-only
  // commands and bounded retries. No default cadence is assumed or written.
  Future<void> _probeUnverifiedSchedule(int link) async {
    final unknown = _periodic.missingSettings;
    if (!_appForeground || unknown.isEmpty) return;
    final stamp = historyNow().toUtc();
    final prior = _lastRecoveryScheduleProbe;
    if (_lastRecoveryScheduleLink == link && prior != null &&
        stamp.difference(prior) < const Duration(minutes: 2)) {
      return;
    }
    _lastRecoveryScheduleLink = link;
    _lastRecoveryScheduleProbe = stamp;
    bool sameLink() => !_disposed && !_userDisconnected && !_otaLocked &&
        _appForeground && ready && _connectionEpoch == link;
    for (final kind in unknown) {
      if (!sameLink()) break;
      _log.note(Observation.settingsRead, kind: kind);
      try {
        final config = await _readTimed(kind).timeout(const Duration(seconds: 3));
        if (!sameLink()) break;
        _periodic.configure(kind, config);
        _log.note(Observation.settingsReply,
            kind: kind, on: config.isOpen, minutes: config.duration);
      } on TimeoutException {
        // There is no SDK cancellation for this command. Do not pile another
        // command onto the same link while the original read may be finishing.
        _log.note(Observation.settingsFailed, kind: kind);
        break;
      } catch (_) {
        _log.note(Observation.settingsFailed, kind: kind);
      }
    }
    if (sameLink()) await _saveCoverage();
  }

  static const defaultMonitoringMinutes = 60;
  static const heartRateIntervals = [30, 60];

  Future<TimedConfig> _readTimed(String kind) => switch (kind) {
    'hr' => _sdk.getTimedHeartRate(),
    'bo' => _sdk.getTimedBloodOxygen(),
    'pressure' => _sdk.getTimedStress(),
    _ => throw UnsupportedError('지원하지 않는 자동 측정 항목입니다.'),
  };

  Future<void> _writeTimed(String kind, TimedConfig config) => switch (kind) {
    'hr' => _sdk.setTimedHeartRate(config),
    'bo' => _sdk.setTimedBloodOxygen(config),
    'pressure' => _sdk.setTimedStress(config),
    _ => throw UnsupportedError('지원하지 않는 자동 측정 항목입니다.'),
  };

  Future<T> _monitoringCommand<T>(
    Future<T> Function(void Function() checkLink, String preferenceKey) action,
  ) async {
    final current = device;
    if (_otaLocked || !ready || busy || _batteryReading != null || _connecting || current == null ||
        !RingSessionArbiter.instance.backgroundOpsAllowed) {
      throw StateError('스마트링 연결을 확인하거나 다른 작업이 끝난 뒤 다시 시도해 주세요.');
    }
    busy = true;
    final epoch = _connectionEpoch;
    void checkLink() {
      if (!ready || epoch != _connectionEpoch || !identical(current, device)) {
        throw StateError('스마트링 연결이 바뀌었습니다. 다시 시도해 주세요.');
      }
    }
    _changed();
    try {
      final value = await action(checkLink, 'rwfit.hr-interval.v1.${identity(current)}');
      await _saveCoverage();
      checkLink();
      return value;
    } catch (_) {
      _log.note(Observation.settingsFailed);
      rethrow;
    } finally {
      busy = false;
      _changed();
    }
  }

  Future<TimedConfig> _applyTimed(
    String kind, int? minutes, void Function() checkLink, {bool? enabled}
  ) async {
    checkLink();
    _log.note(Observation.settingsRead, kind: kind);
    final before = await _readTimed(kind);
    _log.note(Observation.settingsReply, kind: kind, on: before.isOpen, minutes: before.duration);
    checkLink();
    final interval = minutes ?? before.duration;
    if (interval < 5 || interval > 1440) {
      throw StateError('스마트링의 기존 자동 측정 간격을 확인하지 못했습니다.');
    }
    final next = before.copyWith(duration: interval, isOpen: enabled);
    if (before.duration == interval && before.isOpen == next.isOpen) {
      _periodic.configure(kind, before);
      return before;
    }
    _log.note(Observation.settingsWrite, kind: kind, on: next.isOpen, minutes: next.duration);
    await _writeTimed(kind, next);
    checkLink();
    _log.note(Observation.settingsRead, kind: kind);
    final actual = await _readTimed(kind);
    _log.note(Observation.settingsReply, kind: kind, on: actual.isOpen, minutes: actual.duration);
    checkLink();
    _periodic.configure(kind, actual);
    if (actual.duration != interval || actual.isOpen != next.isOpen) {
      _log.note(Observation.settingsMismatch, kind: kind);
      throw StateError('스마트링이 요청한 설정을 적용하지 않았습니다. 장치 설정을 다시 읽어 주세요.');
    }
    return actual;
  }

  Future<TimedConfig> setMonitoring(String kind, bool enabled) =>
      _monitoringCommand((checkLink, _) async {
        // A switch changes only enablement. The ring is the authority for its
        // interval, including on a phone that has never changed this setting.
        return _applyTimed(kind, null, checkLink, enabled: enabled);
      });

  Future<TimedConfig> setHeartRateMonitoringInterval(int minutes) {
    if (!heartRateIntervals.contains(minutes)) {
      throw ArgumentError.value(minutes, 'minutes', '30 또는 60분만 지원합니다.');
    }
    return _monitoringCommand((checkLink, key) async {
      final prefs = await SharedPreferences.getInstance();
      final actual = await _applyTimed('hr', minutes, checkLink);
      await prefs.setInt(key, actual.duration);
      return actual;
    });
  }

  Future<Map<String, TimedConfig>> readMonitoring() =>
      _monitoringCommand((checkLink, _) async {
        final values = <String, TimedConfig>{};
        for (final kind in const ['hr', 'bo', 'pressure']) {
          checkLink();
          _log.note(Observation.settingsRead, kind: kind);
          try {
            final actual = await _readTimed(kind);
            checkLink();
            _periodic.configure(kind, actual);
            values[kind] = actual;
            _log.note(Observation.settingsReply,
                kind: kind, on: actual.isOpen, minutes: actual.duration);
          } catch (_) {
            checkLink(); // Do not return values belonging to a replaced link.
            _log.note(Observation.settingsFailed, kind: kind);
          }
        }
        return values;
      });

  void _begin() {
    if (!ready) throw StateError('Wait for the device capability table or reconnect');
    if (_otaLocked || busy || _batteryReading != null || _connecting) throw StateError('Only one device operation may run at a time');
    busy = true;
    error = null;
    _operation = Completer<void>();
    _changed();
  }
  static HealthType? _manualType(RealtimeMetric? metric) => switch (metric) {
    RealtimeMetric.hr => HealthType.hr,
    RealtimeMetric.bloodOxy => HealthType.bloodOxy,
    RealtimeMetric.hrv => HealthType.hrv,
    RealtimeMetric.pressure => HealthType.pressure,
    RealtimeMetric.bloodSugar => HealthType.bloodSugar,
    RealtimeMetric.bloodPressure => HealthType.bloodBp,
    RealtimeMetric.temperature => HealthType.temperature,
    null => null,
  };

  Future<void> measure(RealtimeMetric metric) async {
    final arbiter = RingSessionArbiter.instance;
    if (!arbiter.backgroundOpsAllowed) {
      throw StateError('다른 스마트링 작업을 먼저 종료해 주세요.');
    }
    // Acquire synchronously, before the first native or storage await.
    _begin();
    arbiter.enter(RingSessionMode.manualMeasure);
    final epoch = _connectionEpoch;
    final operation = _operation;
    _measurement = metric;
    _measureFinished = false;
    _measureArmed = true;
    latestMeasurement = null;
    debugPrint('[RWFIT_MEASURE] start ${metric.name}');
    _log.note(Observation.manualStart, kind: metric.name, manual: true);
    var acknowledged = false;
    var saving = false;
    final terminal = _operation!.future.timeout(const Duration(seconds: 80));
    try {
      await Future.wait<void>([
        _sdk.startRealtimeMeasure(metric).timeout(const Duration(seconds: 10)).then((_) {
          if (identical(operation, _operation) && _measureArmed && epoch == _connectionEpoch && _measurement == metric) {
            acknowledged = true;
            _log.note(Observation.manualAck, kind: metric.name, manual: true);
          }
        }),
        terminal,
      ], eagerError: true);
      final measured = latestMeasurement!;
      final current = device;
      if (current == null || epoch != _connectionEpoch || !connected) {
        throw StateError('스마트링 연결이 변경되었습니다.');
      }
      final shape = switch (measured.type) {
        HealthType.hr => ('hr', 'hr'),
        HealthType.bloodOxy => ('bo', 'bloodOxy'),
        HealthType.pressure => ('pressure', 'pressure'),
        _ => (measured.type?.name ?? 'unknown', 'value'),
      };
      saving = true;
      await store.save(identity(current), SyncResult(type: shape.$1, data: [
        {'items': [{'time': measured.timestampSec, shape.$2: measured.value}], 'source': 'realtime'}
      ]));
      _log.note(Observation.manualComplete, kind: metric.name, manual: true);
      debugPrint('[RWFIT_MEASURE] sample accepted ${metric.name}');
    } catch (e) {
      final reason = e is _ManualMeasurementError
          ? e.reason
          : (epoch != _connectionEpoch || !connected)
              ? ManualFailureReason.linkChanged
              : saving
                  ? ManualFailureReason.localSaveFailed
                  : e is TimeoutException
                      ? (acknowledged ? ManualFailureReason.terminalTimeout : ManualFailureReason.startAckTimeout)
                      : !acknowledged ? ManualFailureReason.startRejected : ManualFailureReason.unknown;
      _log.note(Observation.manualFailed, kind: metric.name, manual: true,
          manualFailure: reason, sdkCode: e is _ManualMeasurementError
              ? e.sdkCode : e is RwfitException ? e.code : null);
      // No health value, raw SDK payload or free-form error text in diagnostics.
      debugPrint('[RWFIT_MEASURE] failed ${metric.name}: ${reason.name}');
      _recordError(e);
      rethrow;
    } finally {
      _manualTerminalGrace?.cancel();
      _manualTerminalGrace = null;
      _measureArmed = false;
      _measurement = null;
      if (_operation?.isCompleted == false) _operation!.complete();
      _operation = null;
      try {
        if (connected && epoch == _connectionEpoch) {
          await _sdk.stopRealtimeMeasure(metric).timeout(const Duration(seconds: 8));
          _log.note(Observation.stopAck, kind: metric.name, manual: true);
          debugPrint('[RWFIT_MEASURE] stop acknowledged ${metric.name}');
          // iOS acknowledges the command before firmware is necessarily idle.
          // Keep ownership during a conservative, uncalibrated drain window.
          if (defaultTargetPlatform == TargetPlatform.iOS) {
            await Future<void>.delayed(const Duration(seconds: 3));
          }
        }
      } catch (e) {
        _log.note(Observation.stopFailed, kind: metric.name, manual: true);
        if (connected && epoch == _connectionEpoch) {
          _noteLoss();
          _requiresReconnect = true;
        }
        _recordError(e);
      } finally {
        busy = false;
        arbiter.exitToBackground();
        _changed();
        // Previously failed stop could leave ready=false but no new native
        // disconnect event to arm the existing recovery timer.
        if (!ready) _scheduleRecovery();
      }
    }
  }

  Future<void> syncHistory() async {
    if (!RingSessionArbiter.instance.backgroundOpsAllowed) {
      throw StateError('다른 스마트링 작업을 먼저 종료해 주세요.');
    }
    _begin();
    syncing = true;
    final trace = _log.generation;
    _observed.clear();
    _lastHistoryMetrics = const {};
    _log.note(Observation.syncBegin, ready: ready, linked: connected, foreground: _appForeground);
    syncError = null;
    history.clear();
    _writeError = null;
    final epoch = _connectionEpoch;
    final operation = _operation;
    final terminal = _operation!.future.timeout(const Duration(minutes: 3));
    final requestId = '${DateTime.now().microsecondsSinceEpoch}-${++_nextHistoryRequest}';
    _activeHistoryRequestId = requestId;
    _latestHistoryRequest = requestId;
    _latestHistoryLink = epoch;
    _committedReply.clear();
    _changed();
    try {
      await Future.wait<void>([
        () async {
          // Confirm storage before asking SDK for potentially destructive sync.
          await store.prepare();
          if (!await _drainHistoryInbox()) throw StateError('Local history replay failed');
          if (epoch != _connectionEpoch || !identical(operation, _operation) ||
              operation?.isCompleted != false || _userDisconnected || _otaLocked || !ready) {
            throw StateError('스마트링 연결이 변경되었습니다.');
          }
          _log.note(Observation.historyRequest);
          await _sdk.syncAllHealthData(requestId: requestId);
          if (identical(operation, _operation)) _log.note(Observation.historyAck);
        }(),
        terminal,
      ], eagerError: true);
      await _writes;
      if (_writeError != null) throw StateError('Local history save failed');
      if (!ready || epoch != _connectionEpoch) {
        throw StateError('스마트링 연결이 변경되었습니다.');
      }
      _lastHistoryMetrics = {
        for (final kind in RingDiagnostics.metrics)
          kind: _committedReply.contains(kind)
              ? HistoryMetricOutcome.persistedResponse
              : _observed.contains(kind)
                  ? HistoryMetricOutcome.observedNotCommitted
                  : HistoryMetricOutcome.noSampleObserved,
      };
      if (trace != null && trace == _log.generation) {
        for (final entry in _lastHistoryMetrics.entries) {
          if (entry.value == HistoryMetricOutcome.noSampleObserved) {
            _log.note(Observation.noSamplesObserved, kind: entry.key);
          }
          _log.note(Observation.historyMetricOutcome, kind: entry.key, metricOutcome: entry.value);
        }
      }
      // This is transfer/storage processing completion, not proof of a new
      // sample or confirmed coverage for every enabled metric.
      _log.note(Observation.syncComplete, records: history.length);
      await _probeUnverifiedSchedule(epoch);
    } catch (e) {
      if (epoch == _connectionEpoch && _latestHistoryRequest == requestId &&
          !_disposed && !_userDisconnected && !_otaLocked) {
        _periodic.interrupted(_committedReply);
        await _saveCoverage();
      }
      _log.note(Observation.syncFailed, timedOut: e is TimeoutException);
      if (e is TimeoutException && connected) {
        _noteLoss();
        _requiresReconnect = true;
      }
      syncError = '스마트링 기록을 가져오지 못했습니다.';
      _recordError(e);
      rethrow;
    } finally {
      await _writes;
      if (_operation?.isCompleted == false) _operation!.complete();
      _operation = null;
      _activeHistoryRequestId = null;
      syncing = false;
      busy = false;
      _changed();
      if (!ready) _scheduleRecovery();
    }
  }
  Future<void> disconnect({bool rememberUserChoice = true}) async {
    if (_otaLocked) throw StateError('Firmware update owns this ring');
    if(rememberUserChoice) {
      _log.note(Observation.manualDisconnect);
      _log.note(Observation.unobserved);
    }
    final oldLink = device;
    final wasActive = state != ConnectState.disconnected &&
        state != ConnectState.failed;
    final teardown = rememberUserChoice && oldLink != null && wasActive
        ? _RingDisconnectBarrier(oldLink)
        : null;
    if (teardown != null) _recentDisconnect = teardown;
    _userDisconnected = true;
    if (rememberUserChoice && _coverageRing != null) {
      _periodic.clear();
      _lossBegan = null;
      unawaited(_saveCoverage());
    }
    _resetCoverage(null);
    unawaited(_setNativeBackgroundRecovery(false));
    _clearBatteryLink();
    _recoverEnabled = false;
    _stopWaitingForRelease();
    _recoveryTimer?.cancel();
    _recoveryTimer = null;
    _connectionEpoch++;
    if (_launchRecoveryActive && _readyWaiter?.isCompleted == false) {
      _readyWaiter!.completeError(StateError('Saved ring recovery was cancelled.'));
    }
    try {
      _finishScan(completed: false);
      if (rememberUserChoice) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_manualDisconnectKey, true);
      }
      await _sdk.stopScan();
      await _sdk.disconnect(suppressAutoReconnect: rememberUserChoice);
      capabilities = null;
      device = null;
      battery = null;
      scanning = false;
      state = ConnectState.disconnected;
      if (teardown != null) teardown.commandDone.complete(true);
      _changed();
    } catch (_) {
      if (teardown != null) teardown.commandDone.complete(false);
      rethrow;
    }
  }
  Future<void> close() async {
    try { await disconnect(rememberUserChoice: false); } finally {
      for (final subscription in _subscriptions) { await subscription.cancel(); }
      _subscriptions.clear();
    }
  }
  @override
  void dispose() {
    _manualTerminalGrace?.cancel();
    _disposed = true;
    _stopWaitingForRelease();
    _recoveryTimer?.cancel();
    _batteryRefreshTimer?.cancel();
    _batteryNotifyTimer?.cancel();
    _scanDeadline?.cancel();
    unawaited(close().catchError((Object _) {}));
    super.dispose();
  }
}
