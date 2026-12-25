import 'dart:io';

import '../core/constants/ring_display_name.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Cross-platform charging / measurement status surface.
///
/// - iOS 16.2+: ActivityKit Live Activity (Lock Screen + Dynamic Island)
/// - Android 16+: ProgressStyle Live Update
/// - Android 15-: ChargingForegroundService + ongoing notification
class RingChargingLiveActivity {
  RingChargingLiveActivity._();

  static const MethodChannel _channel = MethodChannel(
    'com.example.picnique_ring/charging_live_activity',
  );

  static Future<void> sync({
    required bool isCharging,
    int? battery,
    bool isConnected = true,
    String ringName = '스마트링',
    String? measurementLabel,
    String? abnormalValue,
    bool showStopMeasurement = false,
  }) async {
    if (!Platform.isIOS && !Platform.isAndroid) return;
    if (isCharging &&
        (!isConnected || battery == null || battery < 0 || battery > 100))
      return;
    try {
      await _channel.invokeMethod('syncChargingActivity', {
        'isCharging': isCharging,
        'battery': battery,
        'isConnected': isConnected,
        'ringName': ringDisplayName(ringName),
        'measurementLabel': measurementLabel,
        'abnormalValue': abnormalValue,
        'showStopMeasurement': showStopMeasurement,
      });
    } catch (e) {
      debugPrint('[CHARGING_LIVE_ACTIVITY] sync failed: $e');
    }
  }

  static Future<void> end() async {
    if (!Platform.isIOS && !Platform.isAndroid) return;
    try {
      if (Platform.isAndroid) {
        await _channel.invokeMethod('endChargingActivity');
      } else {
        await _channel.invokeMethod('syncChargingActivity', {
          'isCharging': false,
          'isConnected': false,
        });
      }
    } catch (e) {
      debugPrint('[CHARGING_LIVE_ACTIVITY] end failed: $e');
    }
  }
}
