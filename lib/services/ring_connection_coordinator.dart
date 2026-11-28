import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/ring.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ble_command_queue.dart';
import 'package:picnique_rosary_healthcare_smartring/services/battery_notification_service.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_auto_measurement_service.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_background_import_scheduler.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_background_keepalive.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_background_sync.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_connection_service.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_day_boundary_coordinator.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_live_activity.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_data_refresh_notifier.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_live_metrics.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_health_accumulation.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_pending_import.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_sleep_gate.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_sleep_sync_service.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/commands/battery_command.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/repository/ring_repository.dart';
import 'package:picnique_rosary_healthcare_smartring/util/BLEUtil.dart';

/// BLE 연결 유지·자동 재연결·충전/배터리 이벤트를 중앙에서 처리한다.
class RingConnectionCoordinator with WidgetsBindingObserver {
  RingConnectionCoordinator._();
  static final RingConnectionCoordinator instance =
      RingConnectionCoordinator._();

  static const MethodChannel _fg = MethodChannel(
    'com.example.picnique_ring/foreground_service_channel',
  );

  static const _backoffMs = <int>[500, 2000, 5000, 15000, 30000];

  Ring? _ring;
  RingLiveActivity? _liveActivity;
  RingSyncController? _sync;
  StreamSubscription<BatteryStatus>? _batterySub;
  StreamSubscription<void>? _disconnectSub;
  Timer? _reconnectTimer;
  bool _started = false;
  bool _isReconnecting = false;
  Future<void>? _reconnectFuture;
  bool _manualDisconnectRequested = false;
  bool _postConnectInFlight = false;
  int _backoffIndex = 0;
  HealthDataRefreshNotifier? _healthRefresh;

  HealthDataRefreshNotifier? get healthRefresh => _healthRefresh;

  Future<void> start({
    required Ring ring,
    RingLiveActivity? liveActivity,
    RingSyncController? sync,
    HealthDataRefreshNotifier? healthRefresh,
    HealthLiveMetrics? liveMetrics,
  }) async {
    _ring = ring;
    _liveActivity = liveActivity;
    _sync = sync;
    _healthRefresh = healthRefresh;
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    await ring.loadFromPrefs();
    RingBackgroundImportScheduler.instance.bind(
      ring,
      refreshNotifier: healthRefresh,
    );
    RingAutoMeasurementService.instance.bind(
      ring,
      refreshNotifier: healthRefresh,
      liveMetrics: liveMetrics,
    );
    RingSleepSyncService.instance.bindRefreshNotifier(healthRefresh);
    // 야간 수면 감지 — 기상 시 수면 sync + 야간 축적 생체 데이터 병합.
    RingSleepGate.instance.bind(ring, onWake: _onSleepGateWake);
    if (ring.hasSavedDevice) {
      await BatteryNotificationService.ensureReadyForBackgroundAlerts();
    }
    ring.addListener(_onRingProviderChanged);
    _batterySub = RingRepository.instance.batteryUpdates.listen((b) {
      final ring = _ring;
      if (ring == null) return;
      ring.setBatteryAndCharging(b.level, b.charging, fromRealtime: true);
    });
    _disconnectSub = RingRepository.instance.disconnectEvents.listen((_) {
      _handleDisconnected();
    });
    // Stage-3 queue recovery: repeated same-session timeouts escalate here.
    // This coordinator is the ONLY reconnect owner (repository backoff removed).
    RingRepository.instance.bindReconnectHandler(
      () => unawaited(_onQueueRecoveryNeeded()),
    );
    await RingPendingImport.importAll(
      ring: _ring,
      refreshNotifier: _healthRefresh,
    );
    _bindDayBoundary();
    unawaited(_tryReconnect(trigger: 'startup'));
  }

  /// Production hooks for the midnight rollover. The day-boundary coordinator
  /// owns "when"; this wiring owns "what".
  void _bindDayBoundary() {
    final boundary = RingDayBoundaryCoordinator.instance;
    boundary.bindHooks(RingDayBoundaryHooks(
      isRingReady: () {
        final ring = _ring;
        return ring != null &&
            ring.isConnected &&
            ring.sdkReady &&
            RingRepository.instance.isDiscoveryComplete;
      },
      flushPendingImports: () => RingPendingImport.importAll(
        ring: _ring,
        refreshNotifier: _healthRefresh,
      ),
      resyncRingClock: () async {
        final ok = await RingConnectionService.syncTimeAfterConnect();
        if (!ok) throw StateError('ring clock resync failed');
      },
      catchUpDay: (day) async {
        await DbManager.I.open();
        final now = DateTime.now();
        final offset = DateTime(now.year, now.month, now.day)
            .difference(DateTime(day.year, day.month, day.day))
            .inDays;
        if (offset <= 0) return;
        await syncAndSaveSportDetails(
          BleCommandQueue.channel,
          DbManager.I.appDB,
          dayOffset: offset,
        );
      },
      pullToday: () async {
        await DbManager.I.open();
        await syncAndSaveSportDetails(
          BleCommandQueue.channel,
          DbManager.I.appDB,
          dayOffset: 0,
        );
        await RingHealthAccumulation.flushConnectedToApp(
          ring: _ring,
          refreshNotifier: _healthRefresh,
          force: true,
        );
      },
      switchUiDay: (newDayKey) async {
        await _liveActivity?.refresh();
        _healthRefresh?.notifyChanged(DataType.Steps);
        _healthRefresh?.notifyChanged(DataType.HeartRate);
      },
      restoreMonitoring: () async {
        await enableRingAutoMonitoring();
      },
      pullSleepSummary: () => RingSleepSyncService.instance.syncSummary(),
    ));
    boundary.primeToToday();
  }

  Future<void> stop() async {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _ring?.removeListener(_onRingProviderChanged);
    RingBackgroundImportScheduler.instance.unbind();
    RingAutoMeasurementService.instance.unbind();
    RingSleepGate.instance.unbind();
    WidgetsBinding.instance.removeObserver(this);
    await _batterySub?.cancel();
    await _disconnectSub?.cancel();
    _batterySub = null;
    _disconnectSub = null;
    _started = false;
  }

  Future<void> onManualDisconnect() async {
    _manualDisconnectRequested = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    await _ring?.markDisconnected(forgetSaved: true);
  }

  Future<bool> ensureConnected() async {
    final ring = _ring;
    if (ring == null) return false;
    if (ring.isConnected) return true;
    await _tryReconnect(trigger: 'ensure');
    return ring.isConnected;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      RingSleepGate.instance.onAppResumed();
      unawaited(_onAppResumed());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      unawaited(RingPendingImport.importAll(
        ring: _ring,
        refreshNotifier: _healthRefresh,
      ));
    }
  }

  Future<void> _onAppResumed() async {
    await _tryReconnect(trigger: 'resume');
    // Local midnight may have rolled while backgrounded — the boundary
    // coordinator runs catch-up + today init exactly once if so.
    await RingDayBoundaryCoordinator.instance.checkNow(trigger: 'resume');
    await _flushHealthIfConnected();
    if (_ring?.isConnected == true) {
      unawaited(_liveActivity?.refresh());
    }
    await RingSleepSyncService.instance.syncSummaryIfMorningStale();
  }

  Future<void> _flushHealthIfConnected() async {
    final ring = _ring;
    if (ring == null || !ring.isConnected || !ring.sdkReady) return;
    await RingHealthAccumulation.flushConnectedToApp(
      ring: ring,
      refreshNotifier: _healthRefresh,
    );
  }

  void _onRingProviderChanged() {
    RingBackgroundImportScheduler.instance.onRingStateChanged();
    RingAutoMeasurementService.instance.onRingStateChanged();
    RingSleepGate.instance.onRingStateChanged();
  }

  /// SleepGate 기상 감지 — 수면 sync + 야간 축적 생체 데이터 병합.
  void _onSleepGateWake() {
    unawaited(RingSleepSyncService.instance.syncSummary());
    unawaited(RingHealthAccumulation.flushConnectedToApp(
      ring: _ring,
      refreshNotifier: _healthRefresh,
      force: true,
    ));
  }

  /// GATT session unusable after soft recovery — drop the link and reconnect.
  Future<void> _onQueueRecoveryNeeded() async {
    debugPrint('[BLE][coordinator] queue escalated — disconnect + reconnect');
    try {
      await RingRepository.instance.disconnect(manual: false);
    } catch (e) {
      debugPrint('[BLE][coordinator] recovery disconnect failed: $e');
    }
    _scheduleReconnect(trigger: 'queue-recovery');
  }

  void _handleDisconnected() {
    final ring = _ring;
    if (ring == null) return;
    unawaited(_liveActivity?.stop());
    unawaited(ring.markDisconnected(forgetSaved: false));
    if (_manualDisconnectRequested) {
      _manualDisconnectRequested = false;
      return;
    }
    _scheduleReconnect(trigger: 'disconnected');
  }

  void _scheduleReconnect({required String trigger}) {
    if (_manualDisconnectRequested) return;
    final ring = _ring;
    if (ring == null || ring.isConnected) return;
    if (ring.savedAddress == null || ring.savedAddress!.isEmpty) return;

    _reconnectTimer?.cancel();
    final delayMs = _backoffMs[_backoffIndex.clamp(0, _backoffMs.length - 1)];
    _backoffIndex = (_backoffIndex + 1).clamp(0, _backoffMs.length - 1);

    _reconnectTimer = Timer(Duration(milliseconds: delayMs), () {
      unawaited(_tryReconnect(trigger: trigger));
    });
  }

  Future<void> _tryReconnect({required String trigger}) async {
    final ring = _ring;
    if (ring == null || _manualDisconnectRequested) return;
    if (_reconnectFuture != null) {
      debugPrint('[BLE][coordinator] reconnect coalesced($trigger)');
      await _reconnectFuture;
      return;
    }
    _reconnectFuture = _tryReconnectOnce(trigger: trigger);
    try {
      await _reconnectFuture;
    } finally {
      _reconnectFuture = null;
    }
  }

  Future<void> _tryReconnectOnce({required String trigger}) async {
    final ring = _ring;
    if (ring == null || _isReconnecting || _manualDisconnectRequested) return;
    final address = ring.savedAddress;
    if (address == null || address.isEmpty) {
      debugPrint('[BLE][coordinator] skip reconnect($trigger): no saved address');
      return;
    }
    if (ring.isConnected) return;

    if (!Platform.isIOS) {
      final adapterState = await _waitForBluetoothAdapterReady(trigger: trigger);
      if (adapterState != BluetoothAdapterState.on) {
        debugPrint(
          '[BLE][coordinator] skip reconnect($trigger): adapter=$adapterState',
        );
        _scheduleReconnect(trigger: trigger);
        return;
      }
    } else {
      if (!await isBluetoothReady()) {
        _scheduleReconnect(trigger: trigger);
        return;
      }
    }

    ring.setIsReconnecting(true);
    _isReconnecting = true;
    debugPrint('[BLE][coordinator] reconnect begin($trigger) addr=$address');
    try {
      final ok = await _connectAndVerify(address);
      if (!ok) {
        debugPrint('[BLE][coordinator] reconnect failed trigger=$trigger');
        _scheduleReconnect(trigger: trigger);
        return;
      }

      final name = ring.savedName ?? '스마트링';
      await ring.markConnected(name: name, address: address);
      _backoffIndex = 0;
      _reconnectTimer?.cancel();

      await _readBattery(ring);
      await _runAfterConnectSuccess(address, name);
      debugPrint('[BLE][coordinator] reconnect success trigger=$trigger');
    } catch (e) {
      debugPrint('[BLE][coordinator] reconnect error trigger=$trigger err=$e');
      _scheduleReconnect(trigger: trigger);
    } finally {
      _isReconnecting = false;
      if (!ring.isConnected) {
        ring.setIsReconnecting(true);
      }
    }
  }

  Future<void> _runAfterConnectSuccess(String address, String name) async {
    if (_postConnectInFlight) return;
    _postConnectInFlight = true;
    try {
      await _afterConnectSuccess(address, name);
    } finally {
      _postConnectInFlight = false;
    }
  }

  Future<void> _afterConnectSuccess(String address, String name) async {
    final ring = _ring;
    if (ring == null) return;

    // Order: setTime → sdkReady → await day-boundary → post-connect.
    // checkNow before setTime deferred BLE catch-up forever when sdkReady=false.
    if (Platform.isIOS) {
      await Future<void>.delayed(const Duration(seconds: 2));
    }

    var setTimeOk = await RingConnectionService.syncTimeAfterConnect();
    if (!setTimeOk && Platform.isIOS) {
      await Future<void>.delayed(const Duration(seconds: 2));
      setTimeOk = await RingConnectionService.syncTimeAfterConnect();
    }
    // GATT up이면 setTime 타임아웃만으로 post-connect 전체를 죽이지 않는다.
    // (큐 점유로 거짓 실패해도 monitoring/keepalive/flush/sleep 은 진행)
    final gattUp =
        ring.isConnected && RingRepository.instance.isDiscoveryComplete;
    var sdkReady = setTimeOk || gattUp;
    if (!setTimeOk && gattUp) {
      debugPrint(
        '[CONNECT] syncTime timed out but GATT up — keep sdkReady',
      );
    }
    if (ring.sdkReady && !sdkReady) {
      sdkReady = true;
      debugPrint('[CONNECT] syncTime failed but SDK already ready — keep');
    }
    ring.setSdkReady(sdkReady);
    RingBackgroundImportScheduler.instance.onRingStateChanged();
    RingAutoMeasurementService.instance.onRingStateChanged();

    // GATT dead only — do not skip post-connect on setTime-only failure.
    if (!ring.isConnected) {
      debugPrint('[CONNECT] not connected — skip post-connect setup');
      return;
    }

    // Day-boundary BLE catch-up runs after setTime so isRingReady can be true.
    await RingDayBoundaryCoordinator.instance.checkNow(trigger: 'connect');

    final live = _liveActivity;
    if (live != null) {
      await live.start();
    }

    // Persist 0x43 sport slots (steps/cal/distance) — stub was no-op after Dart BLE.
    unawaited(() async {
      try {
        await syncRecent3DaysSportDetailsToDb(BleCommandQueue.channel);
        _healthRefresh?.notifyChanged(DataType.Steps);
      } catch (e) {
        debugPrint('[CONNECT] sport sync failed: $e');
      }
    }());

    try {
      await BleCommandQueue.invoke('enableRealtimeNotifications');
    } catch (_) {}

    // 반지 펌웨어 자동 측정 — iOS는 연결 직후 BLE가 바쁠 때 수동 측정과 충돌하므로 잠시 뒤에 켠다.
    if (Platform.isIOS) {
      unawaited(
        Future<void>.delayed(const Duration(seconds: 15), () async {
          try {
            await BleCommandQueue.waitUntilManualIdle();
            await enableRingAutoMonitoring();
          } catch (e) {
            debugPrint('[CONNECT] delayed auto monitoring failed: $e');
          }
        }),
      );
    } else {
      await enableRingAutoMonitoring();
    }

    try {
      // Ambient always-on FGS removed — BLE sync uses Companion Device /
      // scheduled import. Charging uses ChargingForegroundService / Live Update.
      await _fg.invokeMethod('stopService');
    } catch (_) {}

    await RingBackgroundKeepalive.start(address: address, name: name);
    await BatteryNotificationService.ensureReadyForBackgroundAlerts();

    if (Platform.isIOS) {
      await Future<void>.delayed(const Duration(seconds: 1));
    }

    // 재연결·연결 직후: 반지 내부 저장분 → 앱 DB (오프라인 축적분 강제 pull)
    await RingHealthAccumulation.flushConnectedToApp(
      ring: ring,
      refreshNotifier: _healthRefresh,
      force: true,
    );

    final sync = _sync;
    if (sync != null && !Platform.isIOS) {
      unawaited(sync.run(BleCommandQueue.channel));
    }

    // 연결 직후 수면 요약 sync (big-data GATT 준비된 경우만).
    if (RingRepository.instance.hasBigDataChannel) {
      unawaited(RingSleepSyncService.instance.syncSummary());
    } else {
      debugPrint('[CONNECT] skip sleep sync — big-data channel missing');
    }
  }

  Future<void> _readBattery(Ring ring) async {
    try {
      final result = await BleCommandQueue.invoke<dynamic>('getBatteryLevel');
      if (result is Map) {
        final level = _asInt(result['level'] ?? result['battery']);
        final charging = result['charging'] == true;
        if (level > 0) {
          ring.setBatteryAndCharging(level, charging);
        }
      } else if (result is int) {
        ring.setBattery(result);
      }
    } catch (_) {}
  }

  Future<BluetoothAdapterState> _waitForBluetoothAdapterReady({
    required String trigger,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    BluetoothAdapterState current = await FlutterBluePlus.adapterState.first;
    if (current == BluetoothAdapterState.on) return current;

    final transient = <BluetoothAdapterState>{
      BluetoothAdapterState.unknown,
      BluetoothAdapterState.turningOn,
    };
    if (!transient.contains(current)) return current;

    try {
      current = await FlutterBluePlus.adapterState
          .where((s) => !transient.contains(s))
          .first
          .timeout(timeout);
      debugPrint(
        '[BLE][coordinator] adapter settled ($trigger): was transient → $current',
      );
      return current;
    } on TimeoutException {
      return await FlutterBluePlus.adapterState.first;
    }
  }

  Future<bool> _connectAndVerify(String address) async {
    // Android autoConnect can take tens of seconds — do not retry until wait ends.
    const connectTimeout = Duration(seconds: 35);
    try {
      final ok = await BleCommandQueue
          .invoke<bool>('reconnectKnownDevice', <String, dynamic>{
            'deviceAddress': address,
          })
          .timeout(connectTimeout);
      if (ok == true) return true;
    } catch (_) {}

    try {
      final ok = await BleCommandQueue
          .invoke<bool>('connectDirectly', <String, dynamic>{
            'deviceAddress': address,
          })
          .timeout(connectTimeout);
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
