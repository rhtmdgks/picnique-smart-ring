import '../../services/ring_session_arbiter.dart';
import '../../services/battery_notification_service.dart';
import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'rwfit_history_store.dart';
import 'rwfit_ota.dart';
import 'rwfit_ota_catalog.dart';
import 'rwfit_discovery.dart';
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
class RwfitSession extends ChangeNotifier {
  RwfitSession({required this.store, OtaCatalog? otaCatalog, OtaJournal? otaJournal}) {
    ota = RwfitOta(_SessionOtaPort(this),
        catalog: otaCatalog ?? const VendorOtaCatalog(), journal: otaJournal);
    RingSessionArbiter.instance.addListener(_scheduleRecovery);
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
    _recoveryTimer?.cancel();
    _recoveryTimer = null;
  }

  void leavePicker() {
    if (_pickerDepth > 0) _pickerDepth--;
    if (_pickerDepth == 0 && !ready) _scheduleRecovery();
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
  String? error;
  bool scanning = false;
  bool busy = false;
  bool syncing = false;
  String? syncError;
  int _connectionEpoch = 0;
  bool _measureFinished = false;
  bool _measureArmed = false;
  bool _appForeground = true;
  bool _recoverEnabled = false;
  static const _bindingKey = 'rwfit.binding.v1';
  static const _manualDisconnectKey = 'rwfit.binding.manually-disconnected.v1';
  bool _launchRecoveryStarted = false;
  bool _launchRecoveryActive = false;
  bool _recovering = false;
  bool _recoverySpent = false;
  Timer? _recoveryTimer;
  bool _confirmedSavedLink = false;
  bool _rejectLateRecoveryEvents = false;
  bool _recoveryConnectIssued = false;
  int _recoveryRevision = 0;
  int get recoveryRevision => _recoveryRevision;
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
  bool get waitingForSavedRingReady => connected && _confirmedSavedLink &&
      !ready && !_userDisconnected && !_requiresReconnect && !_rejectLateRecoveryEvents;
  bool get ready => connected && capabilities != null && !_requiresReconnect &&
      (!_userDisconnected || (_connecting && !_launchRecoveryActive && !_recovering));
  String identity(BleDevice d) => rwfitIdentity(d);
  void _changed() {
    if (_disposed) return;
    if (!ready) _scheduleRecovery();
    notifyListeners();
  }

  bool _differentPeer(BleDevice target, String? uuid, String? mac) {
    if ((target.uuid?.isNotEmpty ?? false) && (uuid?.isNotEmpty ?? false)) {
      return target.uuid!.toLowerCase() != uuid!.toLowerCase();
    }
    return target.mac.isNotEmpty && (mac?.isNotEmpty ?? false) &&
        target.mac.toLowerCase() != mac!.toLowerCase();
  }

  bool _matchesPeer(BleDevice target, String? uuid, String? mac) =>
      (target.uuid?.isNotEmpty ?? false)
          ? target.uuid!.toLowerCase() == uuid?.toLowerCase()
          : target.mac.isNotEmpty && target.mac.toLowerCase() == mac?.toLowerCase();

  void _invalidateReadyLink() {
    if (capabilities == null) return;
    _connectionEpoch++;
    capabilities = null;
    _clearBatteryLink();
    if (_operation?.isCompleted == false) {
      _operation!.completeError(StateError('스마트링 연결이 변경되었습니다.'));
    }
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
      if (_rejectLateRecoveryEvents && !_otaOwner) return;
      final target = device;
      if (_userDisconnected && (!_connecting || _launchRecoveryActive)) return;
      if (_launchRecoveryStarted && target == null && !_connecting) return;
      if (target != null && _differentPeer(target, event.uuid, event.mac)) {
        if (event.state == ConnectState.connecting || event.state == ConnectState.connected) {
          _confirmedSavedLink = false;
          _invalidateReadyLink();
          if (event.state == ConnectState.connected && _recoveryConnectIssued &&
              _readyWaiter?.isCompleted == false) {
            _readyWaiter!.completeError(StateError('Unexpected ring during recovery'));
          }
        }
        return;
      }
      if (event.state == ConnectState.connected && target != null &&
          !_connecting && !_matchesPeer(target, event.uuid, event.mac)) return;
      final saved = savedDevice;
      _confirmedSavedLink = event.state == ConnectState.connected &&
          saved != null && _matchesPeer(saved, event.uuid, event.mac);
      final wasConnected = connected;
      // A physical BLE connection does not mean the relaunched SDK can use it.
      if (_launchRecoveryActive && !ready && event.state == ConnectState.connected) return;
      state = event.state;
      debugPrint('[RWFIT_LINK] native state=${state.name}; operation=${_measurement?.name ?? (syncing ? "history" : "none")}');
      if (state == ConnectState.connecting && capabilities != null) {
        // Some native reconnects report connecting without first reporting a loss.
        _invalidateReadyLink();
        if (!_connecting) _scheduleRecovery();
        return;
      }
      if (state == ConnectState.failed || state == ConnectState.disconnected) {
        _connectionEpoch++;
        capabilities = null;
        _clearBatteryLink();
        final failure = StateError(event.reason ?? 'Device disconnected');
        if (_readyWaiter?.isCompleted == false &&
            (!_recoveryConnectIssued || event.state == ConnectState.failed || wasConnected)) {
          _readyWaiter!.completeError(failure);
        }
        if (_operation?.isCompleted == false) _operation!.completeError(failure);
      }
      _changed();
    }, onError: _recordError));
    _subscriptions.add(_sdk.onFunctionMenu.listen(_acceptFunctionMenu, onError: _recordError));
    // The vendor push has no peer identifier. Use it as a refresh hint,
    // never as a reading for whichever ring happens to be connected now.
    _subscriptions.add(_sdk.onBatteryChanged.listen((_) {
      if (_batteryReading == null) _scheduleBatteryRefresh();
    }, onError: _recordError));
    _subscriptions.add(_sdk.onTouchEvent.listen((event) {
      if (_otaLocked) return;
      lastTouch = event;
      if (ready && event.action == TouchAction.singleTap) singleTaps++;
      _changed();
    }, onError: _recordError));
    _subscriptions.add(_sdk.onRealtimeData.listen((data) {
      if (!_measureArmed || _measurement == null || _operation?.isCompleted != false) return;
      final expected = {
        RealtimeMetric.hr: HealthType.hr, RealtimeMetric.bloodOxy: HealthType.bloodOxy,
        RealtimeMetric.hrv: HealthType.hrv, RealtimeMetric.pressure: HealthType.pressure,
        RealtimeMetric.bloodSugar: HealthType.bloodSugar,
        RealtimeMetric.bloodPressure: HealthType.bloodBp,
        RealtimeMetric.temperature: HealthType.temperature,
      }[_measurement];
      if (data.type != expected || !data.value.isFinite || data.value <= 0 ||
          ((data.type == HealthType.bloodOxy || data.type == HealthType.pressure) && data.value > 100)) return;
      latestMeasurement = data;
      if (_measureFinished) _operation!.complete();
      _changed();
    }, onError: _recordError));
    _subscriptions.add(_sdk.onRealtimeMeasureComplete.listen((result) {
      if (!_measureArmed || _measurement == null || _operation?.isCompleted != false) return;
      if (!result.isSuccess) {
        _operation!.completeError(StateError('측정이 완료되지 않았습니다 (SDK ${result.errorCode}).'));
        _changed();
        return;
      }
      _measureFinished = true;
      // iOS completion contains neither a metric nor a success value.
      // Never persist without a valid sample of the requested metric.
      if (latestMeasurement != null) {
        _operation!.complete();
        _changed();
      }
    }, onError: _recordError));
    _subscriptions.add(_sdk.onSyncResult.listen((result) {
      if (!syncing || _operation?.isCompleted != false) return;
      final id = device == null ? '' : identity(device!);
      if (id.isEmpty) { _recordError(StateError('Missing device identity')); return; }
      _writes = _writes.then((_) => store.save(id, result)).catchError((Object e) {
        _writeError = e;
        _recordError(e);
      });
      history.add(result);
      _changed();
    }, onError: _recordError));
    _subscriptions.add(_sdk.onSyncFinish.listen((_) {
      if (syncing && _operation?.isCompleted == false) _operation!.complete();
    }, onError: _recordError));
    _subscriptions.add(_sdk.onSyncError.listen((failure) {
      if (syncing && _operation?.isCompleted == false) {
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

  void setForeground(bool value) {
    final resumed = value && !_appForeground;
    _appForeground = value;
    if (!value) {
      _recoveryTimer?.cancel();
      _recoveryTimer = null;
      _batteryRefreshTimer?.cancel();
      _batteryRefreshTimer = null;
      if (_measurementWaitingForHistory) _changed();
    } else if (!ready) {
      restoreSavedConnectionOnLaunch();
      _scheduleRecovery();
    } else if (resumed) {
      _scheduleBatteryRefresh();
    }
  }

  void _clearBatteryLink() {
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

  Future<void> _readBattery() {
    final existing = _batteryReading;
    if (existing != null) return existing;
    final link = device;
    if (link == null || !ready || !_appForeground || _userDisconnected) {
      return Future.value();
    }
    final epoch = _connectionEpoch;
    return _batteryReading = Future<void>.microtask(() async {
      try {
        if (_disposed || !_appForeground || _userDisconnected || !ready ||
            epoch != _connectionEpoch || !identical(link, device)) {
          return;
        }
        final power = await _sdk.getPower().timeout(const Duration(seconds: 5));
        if (_disposed || !_appForeground || _userDisconnected || !ready ||
            epoch != _connectionEpoch || !identical(link, device) ||
            power < 0 || power > 100) {
          return;
        }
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

  bool get _automaticRecoveryAllowed =>
      !_otaLocked && !_disposed && _appForeground && _recoverEnabled &&
      !_userDisconnected && _pickerDepth == 0 && !scanInProgress &&
      !_launchRecoveryActive;

  bool get _recoveryTransportAvailable =>
      !busy && _batteryReading == null &&
      RingSessionArbiter.instance.backgroundOpsAllowed;

  void _scheduleRecovery() {
    if (!_automaticRecoveryAllowed || ready || _connecting || _recovering ||
        _recoverySpent || _recoveryTimer != null || savedDevice == null ||
        !_recoveryTransportAvailable) return;
    _recoveryTimer = Timer(const Duration(seconds: 2), () {
      _recoveryTimer = null;
      // A release notification can re-arm this timer if another task won.
      if (!_automaticRecoveryAllowed || ready || _connecting || _recovering ||
          !_recoveryTransportAvailable) return;
      unawaited(_recoverOnce());
    });
  }

  Future<void> _recoverOnce() async {
    final saved = savedDevice;
    if (saved == null || identity(saved).isEmpty) return;
    _recovering = true;
    _changed();
    bool mayContinue() =>
        _automaticRecoveryAllowed && _recoveryTransportAvailable &&
        identical(saved, savedDevice);
    try {
      final nativeConnected = await _sdk.isConnected().timeout(const Duration(seconds: 3));
      if (!mayContinue()) return;
      if (!isReadyFor(saved)) {
        _recoverySpent = true;
        if (nativeConnected) {
          await _resumeConnectedRing(saved, mayContinue);
        } else {
          debugPrint('[RWFIT_LINK] one foreground session recovery attempt');
          await _connect(saved, reconnect: true, sessionRecovery: true);
        }
      }
      if (mayContinue() && isReadyFor(saved)) _recoveryRevision++;
    } catch (e) {
      _recoverySpent = true;
      // A failed new link is retired by _connect. A resumed physical link
      // may still deliver a legitimate same-ring menu without another attempt.
      debugPrint('[RWFIT_LINK] recovery failed: ${e is RwfitException ? e.code : e.runtimeType}');
    } finally {
      _recovering = false;
      _changed();
    }
  }

  void _acceptFunctionMenu(FunctionMenu menu) {
    if (_rejectLateRecoveryEvents && !_otaOwner) return;
    if (_userDisconnected && (!_connecting || _launchRecoveryActive)) return;
    final wasReady = ready;
    final current = device;
    if (current == null) return;
    if (!_matchesPeer(current, menu.uuid, menu.mac)) {
      if (_differentPeer(current, menu.uuid, menu.mac)) _invalidateReadyLink();
      return;
    }
    // On a new command the vendor can deliver the menu before link state.
    // Outside a live attempt an old menu cannot resurrect a down link.
    final expectsMenu = _readyWaiter?.isCompleted == false &&
        (!_recovering || _recoveryConnectIssued);
    if (!expectsMenu && !connected && !_otaOwner) return;
    capabilities = menu;
    state = ConnectState.connected;
    if (ready) {
      _recoveryTimer?.cancel();
      _recoveryTimer = null;
    }
    if (_readyWaiter?.isCompleted == false) _readyWaiter!.complete();
    _changed();
    if (!wasReady && !_connecting) _scheduleBatteryRefresh();
  }

  Future<void> _resumeConnectedRing(
    BleDevice saved,
    bool Function() mayContinue,
  ) async {
    final epoch = _connectionEpoch;
    final current = device;
    if (current == null || identity(current).toLowerCase() != identity(saved).toLowerCase()) return;
    final response = await _sdk.resumeConnectedRing(
      saved,
      readCapabilities: !_requiresReconnect,
    ).timeout(const Duration(seconds: 6));
    if (!mayContinue() || epoch != _connectionEpoch || !identical(current, device)) return;
    if (response['samePeer'] != true) {
      _confirmedSavedLink = false;
      if (!ready) state = ConnectState.disconnected;
      return;
    }
    _confirmedSavedLink = true;
    state = ConnectState.connected;
    final payload = response['menu'];
    if (!_requiresReconnect && payload is Map) {
      _acceptFunctionMenu(FunctionMenu.fromMap(payload));
    }
    _changed();
    if (ready || _requiresReconnect) return;

    final prepared = Completer<void>();
    void check() {
      if (!prepared.isCompleted &&
          (isReadyFor(saved) || !mayContinue() || epoch != _connectionEpoch)) {
        prepared.complete();
      }
    }
    addListener(check);
    try {
      check();
      await prepared.future.timeout(const Duration(seconds: 8), onTimeout: () {});
    } finally {
      removeListener(check);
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
    if (_recovering) throw StateError('스마트링 연결을 복구하고 있습니다.');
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
    _recoverySpent = false;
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
    bool sessionRecovery = false,
    VoidCallback? onReady,
  }) async {
    if (_otaLocked || busy || _connecting || _scanStarting || _disposed) {
      throw StateError('Operation already in progress');
    }
    _connecting = true;
    if (!sessionRecovery) _rejectLateRecoveryEvents = false;
    _recoveryTimer?.cancel();
    _recoveryTimer = null;
    _lastRefresh = null;
    error = null;
    capabilities = null;
    _clearBatteryLink();
    _requiresReconnect = false;
    if (sessionRecovery) _connectionEpoch++;
    if (fromColdLaunch || sessionRecovery) {
      device = target;
      state = ConnectState.connecting;
      _changed();
    }
    void checkColdLaunch() {
      if (sessionRecovery && (!_automaticRecoveryAllowed ||
          !identical(savedDevice, target) || !_recoveryTransportAvailable)) {
        throw StateError('Saved ring recovery was interrupted.');
      }
      if (fromColdLaunch &&
          (_disposed || _userDisconnected || !_appForeground || _pickerDepth > 0)) {
        throw StateError('Saved ring recovery was interrupted.');
      }
    }
    try {
      await _batteryReading;
      if (!fromColdLaunch && !sessionRecovery) {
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
      } else if (!sessionRecovery) {
        await initialize();
        await _sdk.stopScan();
        _finishScan(completed: false);
      }
      if (!fromColdLaunch && !sessionRecovery &&
          !previousLinkClosed && await _sdk.isConnected()) {
        await _sdk.disconnect();
      }
      checkColdLaunch();
      if (sessionRecovery && isReadyFor(target)) return;
      device = target;
      final waiter = Completer<void>();
      _readyWaiter = waiter;
      // Attach the failure handler before native callbacks can fire.
      if (!fromColdLaunch || !isReadyFor(target)) {
        final readyFuture = waiter.future.timeout(
          Duration(seconds: (fromColdLaunch || sessionRecovery) ? 15 : 45),
        );
        Future<void> start() async {
          if (sessionRecovery) {
            _recoveryConnectIssued = true;
            await _sdk.recoverBinding(target);
          } else if (reconnect) {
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
          (fromColdLaunch || sessionRecovery)
              ? start().timeout(const Duration(seconds: 10)) : start(),
          readyFuture,
        ], eagerError: true);
      }
      checkColdLaunch();
      final prefs = await SharedPreferences.getInstance();
      if (!isReadyFor(target)) {
        throw StateError('스마트링 연결이 변경되었습니다.');
      }
      if (!fromColdLaunch && !sessionRecovery) {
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
      if (fromColdLaunch || sessionRecovery) {
        if (sessionRecovery) _rejectLateRecoveryEvents = true;
        if (_readyWaiter?.isCompleted == false) _readyWaiter!.complete();
        device = null;
        state = ConnectState.disconnected;
        _clearBatteryLink();
      } else {
        try { await _sdk.disconnect(); } catch (_) {}
      }
      _recordError(e);
      rethrow;
    } finally {
      _recoveryConnectIssued = false;
      _readyWaiter = null;
      _connecting = false;
      _changed();
    }
  }

  /// Reopen an app-local SDK session, even if the OS still lists the ring.
  void restoreSavedConnectionOnLaunch() {
    final saved = savedDevice;
    if (_launchRecoveryStarted || _recoverEnabled || _disposed || _userDisconnected ||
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
    _changed();
  }
  Future<void> reconnectSaved() async {
    if (_otaLocked) throw StateError('Firmware update owns this ring');
    if (_recovering) return;
    final saved = savedDevice;
    if (saved == null) throw StateError('저장된 기기가 없습니다.');
    if (ready && device != null &&
        rwfitIdentity(device!).toLowerCase() == rwfitIdentity(saved).toLowerCase()) {
      return;
    }
    // Keep the complete object for native Android reconnect and iOS identity.
    _recoverySpent = false;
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
    if (running != null) return running;
    if (!ready || _userDisconnected) {
      return userInitiated
          ? Future.error(const RingHistoryRefreshUnavailable(
              '스마트링이 연결된 뒤 다시 새로고침해 주세요.'))
          : Future.value();
    }
    if (!canRefreshHistory) {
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
    if (_otaLocked || !ready || busy || _batteryReading != null ||
        _connecting || _recovering || current == null ||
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
      return await action(checkLink, 'rwfit.hr-interval.v1.${identity(current)}');
    } finally {
      busy = false;
      _changed();
    }
  }

  Future<TimedConfig> _applyTimed(
    String kind, int minutes, void Function() checkLink, {bool? enabled}
  ) async {
    checkLink();
    final before = await _readTimed(kind);
    checkLink();
    final next = before.copyWith(duration: minutes, isOpen: enabled);
    if (before.duration == minutes && before.isOpen == next.isOpen) return before;
    await _writeTimed(kind, next);
    checkLink();
    final actual = await _readTimed(kind);
    checkLink();
    if (actual.duration != minutes || actual.isOpen != next.isOpen) {
      throw StateError('스마트링이 요청한 설정을 적용하지 않았습니다. 장치 설정을 다시 읽어 주세요.');
    }
    return actual;
  }

  int _desiredHeartRateMinutes(SharedPreferences prefs, String key) {
    final stored = prefs.getInt(key);
    return heartRateIntervals.contains(stored) ? stored! : defaultMonitoringMinutes;
  }

  Future<TimedConfig> setMonitoring(String kind, bool enabled) =>
      _monitoringCommand((checkLink, key) async {
        final prefs = await SharedPreferences.getInstance();
        final minutes = kind == 'hr'
            ? _desiredHeartRateMinutes(prefs, key) : defaultMonitoringMinutes;
        return _applyTimed(kind, minutes, checkLink, enabled: enabled);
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
      _monitoringCommand((checkLink, key) async {
        final prefs = await SharedPreferences.getInstance();
        return {
          'hr': await _applyTimed('hr', _desiredHeartRateMinutes(prefs, key), checkLink),
          'bo': await _applyTimed('bo', defaultMonitoringMinutes, checkLink),
          'pressure': await _applyTimed('pressure', defaultMonitoringMinutes, checkLink),
        };
      });

  void _begin() {
    if (!ready) throw StateError('Wait for the device capability table or reconnect');
    if (_otaLocked || busy || _batteryReading != null || _connecting || _recovering) {
      throw StateError('Only one device operation may run at a time');
    }
    busy = true;
    error = null;
    _operation = Completer<void>();
    _changed();
  }
  Future<void> measure(RealtimeMetric metric) async {
    final arbiter = RingSessionArbiter.instance;
    if (!arbiter.backgroundOpsAllowed) {
      throw StateError('다른 스마트링 작업을 먼저 종료해 주세요.');
    }
    // Acquire synchronously, before the first native or storage await.
    _begin();
    arbiter.enter(RingSessionMode.manualMeasure);
    final epoch = _connectionEpoch;
    _measurement = metric;
    _measureFinished = false;
    _measureArmed = true;
    latestMeasurement = null;
    debugPrint('[RWFIT_MEASURE] start ${metric.name}');
    final terminal = _operation!.future.timeout(const Duration(seconds: 80));
    try {
      await Future.wait<void>([
        _sdk.startRealtimeMeasure(metric).timeout(const Duration(seconds: 10)),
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
      await store.save(identity(current), SyncResult(type: shape.$1, data: [
        {'items': [{'time': measured.timestampSec, shape.$2: measured.value}], 'source': 'realtime'}
      ]));
      debugPrint('[RWFIT_MEASURE] sample accepted ${metric.name}');
    } catch (e) {
      debugPrint('[RWFIT_MEASURE] failed ${metric.name}: ${e is RwfitException ? e.code : e.runtimeType}');
      _recordError(e);
      rethrow;
    } finally {
      _measureArmed = false;
      _measurement = null;
      if (_operation?.isCompleted == false) _operation!.complete();
      _operation = null;
      try {
        if (connected && epoch == _connectionEpoch) {
          await _sdk.stopRealtimeMeasure(metric).timeout(const Duration(seconds: 8));
          debugPrint('[RWFIT_MEASURE] stop acknowledged ${metric.name}');
          // iOS acknowledges the command before firmware is necessarily idle.
          // Keep ownership during a conservative, uncalibrated drain window.
          if (defaultTargetPlatform == TargetPlatform.iOS) {
            await Future<void>.delayed(const Duration(seconds: 3));
          }
        }
      } catch (e) {
        if (connected && epoch == _connectionEpoch) _requiresReconnect = true;
        _recordError(e);
      } finally {
        busy = false;
        arbiter.exitToBackground();
        if (_requiresReconnect) _scheduleRecovery();
        _changed();
      }
    }
  }

  Future<void> syncHistory() async {
    if (!RingSessionArbiter.instance.backgroundOpsAllowed) {
      throw StateError('다른 스마트링 작업을 먼저 종료해 주세요.');
    }
    _begin();
    syncing = true;
    syncError = null;
    history.clear();
    _writeError = null;
    final epoch = _connectionEpoch;
    final terminal = _operation!.future.timeout(const Duration(minutes: 3));
    _changed();
    try {
      await Future.wait<void>([
        () async {
          // Confirm storage before asking SDK for potentially destructive sync.
          await store.prepare();
          if (!ready) throw StateError('스마트링 연결이 변경되었습니다.');
          await _sdk.syncAllHealthData();
        }(),
        terminal,
      ], eagerError: true);
      await _writes;
      if (_writeError != null) throw StateError('Local history save failed');
      if (!ready || epoch != _connectionEpoch) {
        throw StateError('스마트링 연결이 변경되었습니다.');
      }
      _recoverySpent = false;
    } catch (e) {
      if (e is TimeoutException && connected && epoch == _connectionEpoch) {
        _requiresReconnect = true;
      }
      syncError = '스마트링 기록을 가져오지 못했습니다.';
      _recordError(e);
      rethrow;
    } finally {
      await _writes;
      if (_operation?.isCompleted == false) _operation!.complete();
      _operation = null;
      syncing = false;
      busy = false;
      if (_requiresReconnect) _scheduleRecovery();
      _changed();
    }
  }
  Future<void> disconnect({bool rememberUserChoice = true}) async {
    if (_otaLocked) throw StateError('Firmware update owns this ring');
    final oldLink = device;
    final wasActive = state != ConnectState.disconnected &&
        state != ConnectState.failed;
    final teardown = rememberUserChoice && oldLink != null && wasActive
        ? _RingDisconnectBarrier(oldLink)
        : null;
    if (teardown != null) _recentDisconnect = teardown;
    _userDisconnected = true;
    _confirmedSavedLink = false;
    _clearBatteryLink();
    _recoverEnabled = false;
    _recoveryTimer?.cancel();
    _recoveryTimer = null;
    _connectionEpoch++;
    if ((_launchRecoveryActive || _recovering) && _readyWaiter?.isCompleted == false) {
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
    _disposed = true;
    RingSessionArbiter.instance.removeListener(_scheduleRecovery);
    _recoveryTimer?.cancel();
    _batteryRefreshTimer?.cancel();
    _batteryNotifyTimer?.cancel();
    _scanDeadline?.cancel();
    unawaited(close().catchError((Object _) {}));
    super.dispose();
  }
}
