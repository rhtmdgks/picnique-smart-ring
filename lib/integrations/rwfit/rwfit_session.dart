import '../../services/ring_session_arbiter.dart';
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
part 'rwfit_measurement_request.dart';

/// A manual refresh that has not started. Cached readings remain available.
class RingHistoryRefreshUnavailable implements Exception {
  const RingHistoryRefreshUnavailable(this.message);
  final String message;
}

/// RWFit-only session. Never shares a BLE connection with the legacy QRing bridge.
/// Contract pinned to the SDK snapshot in Picnique Inc. (be17a8f306e19aa3de2e306c044d94e5d76c691f).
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
  bool get refreshInFlight => _refreshing != null;
  bool _userDisconnected = false;
  bool get userDisconnected => _userDisconnected;
  bool get canRefreshHistory => ready && !_otaLocked && !_userDisconnected && !busy &&
      !_manualRequestPending && !_connecting && !_recovering && !scanInProgress && _pickerDepth == 0 &&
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
  bool _recovering = false;
  bool _recoverySpent = false;
  Timer? _recoveryTimer;
  bool get recovering => _recovering || _recoveryTimer != null;
  bool get recoveryInProgress => _recovering;
  bool _ignoreLinkEvents = false;
  bool _confirmedLinkPeer = false;
  bool _openingRecoveryLink = false;
  bool _connectionCommandIssued = false;
  bool _disconnecting = false;
  bool _manualRequestPending = false;
  int? _measureEpoch;
  int _connectionIntent = 0;
  Completer<void>? _linkDownWaiter;
  bool _disposed = false;
  bool _connecting = false;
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
  bool get ready =>
      connected && capabilities != null && !_requiresReconnect && !_userDisconnected;

  bool get preparingLink => !_ignoreLinkEvents && (connecting || (connected && !ready));
  bool get linkNeedsAttention => _ignoreLinkEvents && !_userDisconnected;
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

  void _invalidateReadyLink() {
    if (capabilities == null) return;
    _connectionEpoch++;
    capabilities = null;
    battery = null;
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
    _subscriptions.add(_sdk.onConnectState.listen(_onConnectState, onError: _recordError));
    _subscriptions.add(_sdk.onFunctionMenu.listen(_onFunctionMenu, onError: _recordError));
    _subscriptions.add(_sdk.onBatteryChanged.listen((b) { battery = b.power; _changed(); }, onError: _recordError));
    _subscriptions.add(_sdk.onTouchEvent.listen((event) {
      if (_otaLocked) return;
      lastTouch = event;
      if (ready && event.action == TouchAction.singleTap) singleTaps++;
      _changed();
    }, onError: _recordError));
    _subscriptions.add(_sdk.onRealtimeData.listen((data) {
      if (!_receivingMeasurement) return;
      final expected = _measurementType(_measurement!);
      if (data.type != expected || !data.value.isFinite || data.value <= 0 ||
          ((data.type == HealthType.bloodOxy || data.type == HealthType.pressure) && data.value > 100)) return;
      latestMeasurement = data;
      if (_measureFinished) _operation!.complete();
      _changed();
    }, onError: _recordError));
    _subscriptions.add(_sdk.onRealtimeMeasureComplete.listen((result) {
      if (!_receivingMeasurement) return;
      if (!result.isSuccess) {
        _operation!.completeError(StateError('측정이 완료되지 않았습니다 (SDK ${result.errorCode}).'));
        _changed();
        return;
      }
      _measureFinished = true;
      // Older bridges can omit the metric. Completion still requires a valid
      // sample of the requested type on the active connection.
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
    try { await _sdk.init(); } catch (e) { _recordError(e); rethrow; }
  }
  bool get _receivingMeasurement =>
      _measureArmed && _measurement != null && _operation?.isCompleted == false &&
      ready && _measureEpoch == _connectionEpoch;

  static HealthType _measurementType(RealtimeMetric metric) => switch (metric) {
    RealtimeMetric.hr => HealthType.hr,
    RealtimeMetric.bloodOxy => HealthType.bloodOxy,
    RealtimeMetric.hrv => HealthType.hrv,
    RealtimeMetric.pressure => HealthType.pressure,
    RealtimeMetric.bloodSugar => HealthType.bloodSugar,
    RealtimeMetric.bloodPressure => HealthType.bloodBp,
    RealtimeMetric.temperature => HealthType.temperature,
  };

  bool _matchesPeer(BleDevice target, String? uuid, String? mac) {
    final expectedUuid = target.uuid?.trim().toLowerCase();
    return expectedUuid != null && expectedUuid.isNotEmpty
        ? expectedUuid == uuid?.trim().toLowerCase()
        : target.mac.trim().isNotEmpty &&
            target.mac.trim().toLowerCase() == mac?.trim().toLowerCase();
  }

  void _onConnectState(ConnectStateEvent event) {
    final target = device;
    if (_disposed || _userDisconnected || (_ignoreLinkEvents && !_otaOwner) ||
        target == null) return;
    if (_differentPeer(target, event.uuid, event.mac)) {
      if (event.state == ConnectState.connecting || event.state == ConnectState.connected) {
        _confirmedLinkPeer = false;
        _invalidateReadyLink();
      }
      return;
    }
    final wasConnected = connected;
    if (event.state == ConnectState.connected) {
      if (!_matchesPeer(target, event.uuid, event.mac)) return;
      _confirmedLinkPeer = true;
    }
    state = event.state;
    debugPrint('[RWFIT_LINK] native state=${state.name}; operation=${_measurement?.name ?? (syncing ? "history" : "none")}');
    if (state == ConnectState.connecting && capabilities != null) {
      _confirmedLinkPeer = false;
      _invalidateReadyLink();
      return;
    }
    if (state == ConnectState.failed || state == ConnectState.disconnected) {
      _connectionEpoch++;
      _confirmedLinkPeer = false;
      capabilities = null;
      battery = null;
      final failure = StateError(event.reason ?? 'Device disconnected');
      final down = _linkDownWaiter;
      if (down != null && !down.isCompleted && state == ConnectState.disconnected) {
        down.complete();
      } else if (_readyWaiter?.isCompleted == false &&
          (state == ConnectState.failed || !_openingRecoveryLink || wasConnected)) {
        if (_openingRecoveryLink) _ignoreLinkEvents = true;
        _readyWaiter!.completeError(failure);
      }
      if (_operation?.isCompleted == false) _operation!.completeError(failure);
    }
    if (!ready) _scheduleRecovery();
    _changed();
  }

  void _onFunctionMenu(FunctionMenu menu) {
    final target = device;
    if (_disposed || _userDisconnected || (_ignoreLinkEvents && !_otaOwner) ||
        target == null) return;
    if (!_matchesPeer(target, menu.uuid, menu.mac)) {
      if (_differentPeer(target, menu.uuid, menu.mac)) _invalidateReadyLink();
      return;
    }
    // An unsolicited menu after a loss is not evidence of a new connection.
    // Explicit connect consumes its own matching menu; passive reconnect first
    // needs a confirmed connected event for the same peer.
    final expectsMenu = _connectionCommandIssued && _readyWaiter?.isCompleted == false;
    if (!expectsMenu && !(connected && _confirmedLinkPeer) && !_otaOwner) return;
    _confirmedLinkPeer = true;
    capabilities = menu;
    state = ConnectState.connected;
    if (_readyWaiter?.isCompleted == false) _readyWaiter!.complete();
    if (ready) {
      _recoveryTimer?.cancel();
      _recoveryTimer = null;
    }
    _changed();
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
    if (_otaLocked || busy || _connecting || _disconnecting || connected) {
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
    _appForeground = value;
    if (!value) {
      _recoveryTimer?.cancel();
      _recoveryTimer = null;
    } else if (!ready) {
      _scheduleRecovery();
    }
    _changed();
  }

  bool get _mayRecover =>
      !_otaLocked && !_disposed && _appForeground && _recoverEnabled &&
      !_userDisconnected && _pickerDepth == 0 && savedDevice != null &&
      !_ignoreLinkEvents;

  void _scheduleRecovery() {
    if (!_mayRecover || ready || _recovering || _recoverySpent ||
        _recoveryTimer != null || busy || _connecting || _disconnecting ||
        scanInProgress || !RingSessionArbiter.instance.backgroundOpsAllowed) return;
    _recoveryTimer = Timer(const Duration(seconds: 2), () {
      _recoveryTimer = null;
      if (!_mayRecover || ready) {
        _changed();
        return;
      }
      if (busy || _connecting || _disconnecting || scanInProgress ||
          !RingSessionArbiter.instance.backgroundOpsAllowed) {
        // Another operation still owns the transport; its release will recheck.
        _changed();
        return;
      }
      unawaited(_recoverOnce());
    });
  }

  Future<void> _recoverOnce() async {
    final saved = savedDevice;
    if (saved == null || !_mayRecover || _recovering || _recoverySpent) return;
    _recoverySpent = true;
    _recovering = true;
    _changed();
    try {
      debugPrint('[RWFIT_LINK] one foreground recovery attempt');
      await _connect(saved, reconnect: true, automatic: true);
    } catch (e) {
      debugPrint('[RWFIT_LINK] recovery failed: ${e is RwfitException ? e.code : e.runtimeType}');
    } finally {
      _recovering = false;
      _changed();
    }
  }

  bool isReadyFor(BleDevice target) =>
      ready && device != null &&
      identity(device!).isNotEmpty &&
      identity(device!).toLowerCase() == identity(target).toLowerCase();

  Future<void> connect(
    BleDevice target, {
    bool reconnect = false,
    VoidCallback? onReady,
  }) async {
    if (_otaLocked) throw StateError('Firmware update owns this ring');
    if (isReadyFor(target)) {
      onReady?.call();
      return;
    }
    _recoverySpent = false;
    await _connect(target, reconnect: reconnect, onReady: onReady);
  }

  Future<void> _connect(
    BleDevice target, {
    required bool reconnect,
    bool automatic = false,
    VoidCallback? onReady,
  }) async {
    if (_otaLocked || busy || _connecting || _disconnecting || _scanStarting ||
        _disposed || (_recovering && !automatic)) {
      throw StateError('Operation already in progress');
    }
    final intent = ++_connectionIntent;
    _connecting = true;
    _recoveryTimer?.cancel();
    _recoveryTimer = null;
    if (!automatic) {
      _userDisconnected = false;
      _ignoreLinkEvents = false;
    }
    void checkIntent() {
      if (_connectionIntent != intent || _userDisconnected || _disposed ||
          (automatic && !_mayRecover)) {
        throw StateError('Connection request ended');
      }
    }

    try {
      await _ensureScanPermissions();
      checkIntent();
      await initialize().timeout(const Duration(seconds: 8));
      checkIntent();
      await _sdk.stopScan().timeout(const Duration(seconds: 8));
      checkIntent();
      _finishScan(completed: false);

      // A native reconnect can finish while the probe is outstanding. Preserve
      // its accepted capability table before taking ownership or clearing state.
      final nativeConnected = await _sdk.isConnected().timeout(const Duration(seconds: 5));
      checkIntent();
      if (automatic && isReadyFor(target)) return;
      if (nativeConnected) {
        if (automatic) {
          if (!connected || !_confirmedLinkPeer || device == null ||
              identity(device!).toLowerCase() != identity(target).toLowerCase()) {
            throw StateError('The connected ring could not be verified');
          }
          final down = Completer<void>();
          _linkDownWaiter = down;
          try {
            await _sdk.disconnect(onlyDevice: target).timeout(const Duration(seconds: 5));
            checkIntent();
            await down.future.timeout(const Duration(seconds: 5));
          } finally {
            _linkDownWaiter = null;
          }
        } else {
          await _sdk.disconnect().timeout(const Duration(seconds: 5));
        }
      }
      checkIntent();
      if (automatic && isReadyFor(target)) return;

      _lastRefresh = null;
      error = null;
      _connectionEpoch++;
      _confirmedLinkPeer = false;
      capabilities = null;
      battery = null;
      _requiresReconnect = false;
      state = ConnectState.connecting;
      device = target;
      _openingRecoveryLink = automatic;
      final waiter = Completer<void>();
      _readyWaiter = waiter;
      _changed();
      final readyFuture = waiter.future.timeout(Duration(seconds: automatic ? 12 : 45));
      await Future.wait<void>([
        () async {
          if (reconnect) {
            if (!automatic && Platform.isIOS) {
              await _sdk.iosSetBindedStatus(true).timeout(const Duration(seconds: 5));
              checkIntent();
            }
            _connectionCommandIssued = true;
            await (automatic ? _sdk.reconnectBound(target) : _sdk.reconnect(target))
                .timeout(const Duration(seconds: 8));
          } else {
            _connectionCommandIssued = true;
            await _sdk.connect(target).timeout(const Duration(seconds: 8));
          }
        }(),
        readyFuture,
      ], eagerError: true);
      checkIntent();
      if (!isReadyFor(target)) {
        throw StateError('스마트링 연결이 변경되었습니다.');
      }
      if (!automatic) {
        if (!reconnect && Platform.isIOS) {
          await _sdk.iosSetBindedStatus(true).timeout(const Duration(seconds: 5));
          checkIntent();
        }
        final prefs = await SharedPreferences.getInstance();
        checkIntent();
        await prefs.setString('rwfit.binding.v1', jsonEncode(target.toMap()));
        checkIntent();
        if (!isReadyFor(target)) {
          throw StateError('스마트링 연결이 변경되었습니다.');
        }
        savedDevice = target;
        _recoverEnabled = true;
      }
      _changed();
      onReady?.call();
      final epoch = _connectionEpoch;
      try {
        final power = await _sdk.getPower().timeout(const Duration(seconds: 8));
        if (_connectionIntent == intent && ready && _connectionEpoch == epoch) battery = power;
      } catch (_) {
        // A transient battery read is not a failed pairing.
      }
    } catch (e) {
      if (_connectionIntent == intent && !_userDisconnected && !_disposed) {
        _ignoreLinkEvents = true;
        _confirmedLinkPeer = false;
        capabilities = null;
        battery = null;
        state = ConnectState.disconnected;
        _requiresReconnect = true;
        _recordError(e);
        // Never tear down an unverified peer after automatic recovery.
        if (!automatic) {
          try { await _sdk.disconnect().timeout(const Duration(seconds: 5)); } catch (_) {}
        }
      }
      rethrow;
    } finally {
      final waiter = _readyWaiter;
      if (waiter != null && !waiter.isCompleted) waiter.complete();
      _readyWaiter = null;
      _openingRecoveryLink = false;
      _connectionCommandIssued = false;
      _connecting = false;
      _changed();
    }
  }

  Future<void> restoreBinding() async {
    await ota.restore();
    final prefs = await SharedPreferences.getInstance();
    final encoded = prefs.getString('rwfit.binding.v1');
    if (encoded != null) {
      try { savedDevice = BleDevice.fromMap(jsonDecode(encoded) as Map); }
      catch (_) { savedDevice = null; }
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
    _recoverySpent = false;
    await _connect(saved, reconnect: true);
  }
  Future<void> forgetBinding() async {
    await disconnect();
    if (Platform.isIOS) await _sdk.iosSetBindedStatus(false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('rwfit.binding.v1');
    savedDevice = null;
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
    if (_otaLocked || !ready || busy || _connecting || current == null ||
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
    } on TimeoutException {
      if (ready && epoch == _connectionEpoch && identical(current, device)) {
        // A timed-out SET may still have reached the ring. Do not replay it
        // or let an old response unlock the same connection for new commands.
        _requiresReconnect = true;
      }
      rethrow;
    } finally {
      busy = false;
      _changed();
    }
  }

  static const _monitoringResponseTimeout = Duration(seconds: 8);
  Future<TimedConfig> _applyTimed(
    String kind, int minutes, void Function() checkLink, {bool? enabled}
  ) async {
    checkLink();
    final before = await _readTimed(kind).timeout(_monitoringResponseTimeout);
    checkLink();
    final next = before.copyWith(duration: minutes, isOpen: enabled);
    if (before.duration == minutes && before.isOpen == next.isOpen) return before;
    await _writeTimed(kind, next).timeout(_monitoringResponseTimeout);
    checkLink();
    final actual = await _readTimed(kind).timeout(_monitoringResponseTimeout);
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
      checkLink();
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
    if (_otaLocked || busy || _connecting) throw StateError('Only one device operation may run at a time');
    busy = true;
    error = null;
    _operation = Completer<void>();
    _changed();
  }
  Future<RealtimeData> measure(
    RealtimeMetric metric, {
    VoidCallback? onAccepted,
  }) async {
    final arbiter = RingSessionArbiter.instance;
    if (!arbiter.backgroundOpsAllowed) {
      throw StateError('다른 스마트링 작업을 먼저 종료해 주세요.');
    }
    // Acquire synchronously, before the first native or storage await.
    _begin();
    arbiter.enter(RingSessionMode.manualMeasure);
    final epoch = _connectionEpoch;
    _measurement = metric;
    _measureEpoch = epoch;
    _measureFinished = false;
    _measureArmed = true;
    latestMeasurement = null;
    debugPrint('[RWFIT_MEASURE] start ${metric.name}');
    final operation = _operation!;
    final terminal = operation.future.timeout(const Duration(seconds: 80));
    var startAcknowledged = false;
    var persisted = false;
    try {
      await Future.wait<void>([
        _sdk.startRealtimeMeasure(metric).timeout(const Duration(seconds: 10)).then((_) {
          if (identical(_operation, operation) && _connectionEpoch == epoch && ready) {
            startAcknowledged = true;
            onAccepted?.call();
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
      await store.save(identity(current), SyncResult(type: shape.$1, data: [
        {'items': [{'time': measured.timestampSec, shape.$2: measured.value}], 'source': 'realtime'}
      ]));
      persisted = true;
      debugPrint('[RWFIT_MEASURE] sample accepted ${metric.name}');
      return measured;
    } catch (e) {
      if (!startAcknowledged && e is! RwfitException &&
          connected && epoch == _connectionEpoch) {
        // The request may already have reached the ring. Clean up below,
        // then repair the link independently of this tap.
        _requiresReconnect = true;
      }
      debugPrint('[RWFIT_MEASURE] failed ${metric.name}: ${e is RwfitException ? e.code : e.runtimeType}');
      _recordError(e);
      rethrow;
    } finally {
      _measureArmed = false;
      _measurement = null;
      _measureEpoch = null;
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
        if (ready && epoch == _connectionEpoch && persisted) {
          // One recovery per episode. A completed, still-ready link can face a
          // fresh failure later without creating a retry loop on a flapping link.
          _recoverySpent = false;
        }
        busy = false;
        arbiter.exitToBackground();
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
    final operation = _operation!;
    final terminal = operation.future.timeout(const Duration(minutes: 3));
    _changed();
    try {
      await Future.wait<void>([
        () async {
          // Confirm storage before asking SDK for potentially destructive sync.
          await store.prepare();
          if (!ready || epoch != _connectionEpoch || !identical(_operation, operation)) {
            throw StateError('스마트링 연결이 변경되었습니다.');
          }
          await _sdk.syncAllHealthData();
        }(),
        terminal,
      ], eagerError: true);
      await _writes;
      if (_writeError != null) throw StateError('Local history save failed');
      if (!ready || epoch != _connectionEpoch) {
        throw StateError('스마트링 연결이 변경되었습니다.');
      }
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
      _changed();
    }
  }
  Future<void> disconnect() async {
    if (_otaLocked) throw StateError('Firmware update owns this ring');
    if (_disconnecting) return;
    _disconnecting = true;
    _userDisconnected = true;
    _recoverEnabled = false;
    _ignoreLinkEvents = true;
    _confirmedLinkPeer = false;
    _connectionIntent++;
    _recoveryTimer?.cancel();
    _recoveryTimer = null;
    _connectionEpoch++;
    final failure = StateError('Device disconnected');
    if (_readyWaiter?.isCompleted == false) _readyWaiter!.completeError(failure);
    if (_operation?.isCompleted == false) _operation!.completeError(failure);
    if (_linkDownWaiter?.isCompleted == false) _linkDownWaiter!.complete();
    capabilities = null;
    device = null;
    battery = null;
    state = ConnectState.disconnected;
    _finishScan(completed: false);
    _changed();
    try {
      try {
        await _sdk.stopScan().timeout(const Duration(seconds: 5));
      } finally {
        await _sdk.disconnect().timeout(const Duration(seconds: 5));
      }
    } finally {
      _disconnecting = false;
      _changed();
    }
  }
  Future<void> close() async {
    try { await disconnect(); } finally {
      for (final subscription in _subscriptions) { await subscription.cancel(); }
      _subscriptions.clear();
    }
  }
  @override
  void dispose() {
    _disposed = true;
    _recoveryTimer?.cancel();
    _scanDeadline?.cancel();
    unawaited(close().catchError((Object _) {}));
    super.dispose();
  }
}
