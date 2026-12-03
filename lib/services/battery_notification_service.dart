import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../l10n/picnique_locale.dart';
import 'ring_battery_alert_copy.dart';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_charging_live_activity.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 스마트링 배터리·충전 로컬 알림 (Android / iOS).
class BatteryNotificationService {
  BatteryNotificationService._();

  // v1 was automatically written true on startup, so it is not user consent.
  static const prefsKeyEnabled = 'picnique.ring-alerts.opt-in.v2';
  static const lowThreshold = 20;
  static const resetThreshold = 25;
  static const fullChargeThreshold = 95;

  static const _lowNotificationId = 1001;
  static const _chargingNotificationId = 1002;
  static const _fullChargeNotificationId = 1003;

  static const _lowChannelId = 'battery_low_alert';
  static const _lowChannelName = '배터리 부족 알림';
  static const _chargingChannelId = 'ring_charging_alert';
  static const _chargingChannelName = '충전 알림';

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;
  static Future<void>? _initializing;
  static Future<void>? _queued;
  static Future<void> _serialize(Future<void> Function() action) {
    final next = (_queued ?? Future<void>.value()).then((_) => action());
    final tail = next.catchError((Object _) {});
    _queued = tail;
    return next.whenComplete(() {
      if (identical(_queued, tail)) _queued = null;
    });
  }

  static String _episode(String ring) =>
      'picnique.ring-alerts.low.v2.${sha256.convert(utf8.encode(ring.trim().toLowerCase()))}';
  static bool? _lastChargingState;
  static int? _lastChargingProgressLevel;
  static DateTime? _lastChargingProgressAt;
  static bool _fullChargeNotified = false;

  static Future<void> initialize() {
    if (_initialized) return Future.value();
    return _initializing ??= _initialize().whenComplete(
      () => _initializing = null,
    );
  }

  static Future<void> _initialize() async {
    const android = AndroidInitializationSettings('ic_ring_battery_alert');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
    );

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        _lowChannelId,
        _lowChannelName,
        description: '스마트링 배터리가 부족할 때 알려줍니다.',
        importance: Importance.high,
      ),
    );

    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        _chargingChannelId,
        _chargingChannelName,
        description: '스마트링 충전 상태를 알려줍니다.',
        importance: Importance.defaultImportance,
      ),
    );

    _initialized = true;
  }

  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(prefsKeyEnabled) ?? false;
  }

  /// Link/reconnect alone must never prompt for notification permission.
  static Future<void> ensureReadyForBackgroundAlerts() => initialize();

  static Future<void> setEnabled(bool enabled) => _serialize(() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(prefsKeyEnabled, enabled)) {
      throw StateError('Unable to save the notification preference');
    }
    if (!enabled) {
      _lastChargingState = null;
      _lastChargingProgressLevel = null;
      _lastChargingProgressAt = null;
      _fullChargeNotified = false;
      await _plugin.cancel(_lowNotificationId);
      await _plugin.cancel(_chargingNotificationId);
      await _plugin.cancel(_fullChargeNotificationId);
    }
  });

  static Future<bool> requestNotificationPermission() async {
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      final granted = await android.requestNotificationsPermission();
      return granted ?? false;
    }

    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      final result = await ios.requestPermissions(
        alert: true,
        badge: false,
        sound: true,
      );
      return result ?? false;
    }

    return false;
  }

  static Future<bool> hasNotificationPermission({
    bool lowChannel = false,
  }) async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      if (await android.areNotificationsEnabled() != true) return false;
      if (lowChannel) {
        // Android 8+: allow the user to mute just this channel even when app
        // notifications overall are on. Below Android 8 the list is empty.
        final channels = await android.getNotificationChannels();
        if (channels?.any(
              (c) => c.id == _lowChannelId && c.importance == Importance.none,
            ) ==
            true) {
          return false;
        }
      }
      return true;
    }

    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      final settings = await ios.checkPermissions();
      return settings?.isEnabled ?? false;
    }

    return false;
  }

  /// Called only with a valid SDK reading from the current link. Persist the
  /// low episode per ring so another tab, reconnect, or process restart cannot
  /// ring again until a fresh reading reaches the recovery threshold.
  static Future<void> onBatteryLevel(
    int? battery, {
    String ring = 'legacy',
    bool Function()? stillConnected,
  }) async {
    if (battery == null ||
        battery < 0 ||
        battery > 100 ||
        ring.trim().isEmpty) {
      return;
    }
    try {
      await _serialize(() async {
        if (stillConnected?.call() == false) return;
        final prefs = await SharedPreferences.getInstance();
        final key = _episode(ring);
        final latched = prefs.getBool(key) ?? false;
        if (battery >= resetThreshold) {
          if (latched) await prefs.remove(key);
          return;
        }
        if (battery > lowThreshold ||
            latched ||
            prefs.getBool(prefsKeyEnabled) != true) {
          return;
        }
        await initialize();
        if (!await hasNotificationPermission(lowChannel: true) ||
            stillConnected?.call() == false) {
          return;
        }
        final preferred =
            prefs.getString(PicniqueLanguage.preferenceKey) ??
            PicniqueLanguage.resolveDeviceLocales(
              PlatformDispatcher.instance.locales,
              PicniqueLanguage.supportedLocales,
            ).languageCode;
        // Arm before posting to survive process death after delivery.
        if (!await prefs.setBool(key, true)) return;
        try {
          if (stillConnected?.call() == false) {
            await prefs.remove(key);
            return;
          }
          await _showLowBatteryAlert(battery, ringBatteryAlertCopy(preferred));
        } catch (_) {
          await prefs.remove(
            key,
          ); // OS submission failed; allow the next real reading to retry.
          rethrow;
        }
      });
    } catch (e) {
      debugPrint('[BATTERY_ALERT] delivery unavailable: ${e.runtimeType}');
    }
  }

  static Future<void> onChargingState({
    required bool isCharging,
    int? battery,
    bool isConnected = true,
    String? ringName,
  }) async {
    if (!await isEnabled()) return;

    final wasCharging = _lastChargingState ?? false;
    _lastChargingState = isCharging;

    if (isCharging) {
      _fullChargeNotified = false;
      if (!wasCharging) {
        _lastChargingProgressLevel = battery;
        _lastChargingProgressAt = DateTime.now();
      }
      // iOS: Live Activity only (no banner alert).
      // Android: Live Update (16+) / FGS ongoing (15-).
      await RingChargingLiveActivity.sync(
        isCharging: true,
        battery: battery,
        isConnected: isConnected,
        ringName: ringName ?? '스마트링',
      );
      return;
    }

    if (wasCharging) {
      await RingChargingLiveActivity.end();
      final level = battery ?? _lastChargingProgressLevel ?? 0;
      if (level >= fullChargeThreshold && !_fullChargeNotified) {
        if (await hasNotificationPermission()) {
          await _showFullChargeAlert(level);
        }
        _fullChargeNotified = true;
      }
      await _plugin.cancel(_chargingNotificationId);
      _lastChargingProgressLevel = null;
      _lastChargingProgressAt = null;
    }
  }

  static Future<void> onChargingProgress(
    int? battery, {
    bool isConnected = true,
    String? ringName,
  }) async {
    if (battery == null) return;
    if (!await isEnabled()) return;
    if (_lastChargingState != true) return;

    final lastLevel = _lastChargingProgressLevel;
    final lastAt = _lastChargingProgressAt;
    final now = DateTime.now();
    final levelDelta = lastLevel == null ? 999 : (battery - lastLevel).abs();
    final timeElapsed = lastAt == null
        ? const Duration(hours: 1)
        : now.difference(lastAt);

    // Live Activity / Live Update: update more frequently than old banners.
    final shouldUpdateSurface = levelDelta >= 1 || timeElapsed.inMinutes >= 1;
    if (shouldUpdateSurface) {
      await RingChargingLiveActivity.sync(
        isCharging: true,
        battery: battery,
        isConnected: isConnected,
        ringName: ringName ?? '스마트링',
      );
      _lastChargingProgressLevel = battery;
      _lastChargingProgressAt = now;
    }

    if (battery >= fullChargeThreshold && !_fullChargeNotified) {
      if (await hasNotificationPermission()) {
        await _showFullChargeAlert(battery);
      }
      _fullChargeNotified = true;
    }
  }

  static Future<void> _showLowBatteryAlert(
    int battery,
    RingBatteryAlertCopy copy,
  ) async {
    await _plugin.show(
      _lowNotificationId,
      copy.title,
      copy.body.replaceAll('{n}', '$battery'),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _lowChannelId,
          _lowChannelName,
          channelDescription: '스마트링 배터리가 부족할 때 알려줍니다.',
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_ring_battery_alert',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: false,
          presentBanner: true,
          presentList: true,
          presentSound: true,
        ),
      ),
    );
  }

  static Future<void> _showFullChargeAlert(int battery) async {
    try {
      await _plugin.show(
        _fullChargeNotificationId,
        '충전 완료',
        '스마트링 배터리가 $battery%입니다. 충전이 완료되었습니다.',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _chargingChannelId,
            _chargingChannelName,
            channelDescription: '스마트링 충전 상태를 알려줍니다.',
            importance: Importance.high,
            priority: Priority.high,
            icon: 'ic_ring_battery_alert',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
      );
      await _plugin.cancel(_chargingNotificationId);
    } catch (e) {
      debugPrint('[CHARGING_ALERT] full charge show failed: $e');
    }
  }
}
