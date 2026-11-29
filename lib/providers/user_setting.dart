import 'package:flutter/foundation.dart';
import 'package:picnique_rosary_healthcare_smartring/services/battery_notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DailyActivityGoals {
  const DailyActivityGoals({
    required this.caloriesKcal,
    required this.steps,
    required this.distanceMeters,
  });

  static const defaults = DailyActivityGoals(
    caloriesKcal: 300,
    steps: 10000,
    distanceMeters: 3000,
  );
  static const maxCaloriesKcal = 5000;
  static const maxSteps = 100000;
  static const minDistanceMeters = 10;
  static const maxDistanceMeters = 100000;

  final int caloriesKcal, steps, distanceMeters;

  double get distanceKm => distanceMeters / 1000;
  int get caloriesInStorageUnits => caloriesKcal * 1000;

  bool get isValid =>
      _inRange(caloriesKcal, 1, maxCaloriesKcal) &&
      _inRange(steps, 1, maxSteps) &&
      _inRange(distanceMeters, minDistanceMeters, maxDistanceMeters) &&
      distanceMeters % 10 == 0;

  static bool _inRange(int? value, int min, int max) =>
      value != null && value >= min && value <= max;

  static DailyActivityGoals _fromPrefs(Object? stored) {
    if (stored is! List<String> || stored.length != 3) return defaults;
    final calories = int.tryParse(stored[0]);
    final steps = int.tryParse(stored[1]);
    final meters = int.tryParse(stored[2]);
    return DailyActivityGoals(
      caloriesKcal: _inRange(calories, 1, maxCaloriesKcal)
          ? calories!
          : defaults.caloriesKcal,
      steps: _inRange(steps, 1, maxSteps) ? steps! : defaults.steps,
      distanceMeters:
          _inRange(meters, minDistanceMeters, maxDistanceMeters) &&
              meters! % 10 == 0
          ? meters
          : defaults.distanceMeters,
    );
  }
}

class UserSetting with ChangeNotifier {
  static const _kChargeAlarm = BatteryNotificationService.prefsKeyEnabled;
  static const _kActivityGoals = 'picnique.daily-activity-goals.v1';

  bool _isBluetoothOn = false;
  bool _isChargeAlarmOn = false;
  bool _loaded = false;
  DailyActivityGoals _activityGoals = DailyActivityGoals.defaults;

  bool get isBluetoothOn => _isBluetoothOn;
  bool get isChargeAlarmOn => _isChargeAlarmOn;
  bool get isLoaded => _loaded;
  DailyActivityGoals get activityGoals => _activityGoals;

  Future<void> loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    _activityGoals = DailyActivityGoals._fromPrefs(prefs.get(_kActivityGoals));
    _isChargeAlarmOn = prefs.getBool(_kChargeAlarm) ?? true;
    if (!prefs.containsKey(_kChargeAlarm)) {
      await prefs.setBool(_kChargeAlarm, true);
    }
    _loaded = true;
    notifyListeners();
  }

  Future<bool> setActivityGoals(DailyActivityGoals goals) async {
    if (!goals.isValid) throw ArgumentError('Invalid daily activity goals');
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setStringList(_kActivityGoals, [
      goals.caloriesKcal.toString(),
      goals.steps.toString(),
      goals.distanceMeters.toString(),
    ]);
    if (!saved) {
      await prefs.reload();
      return false;
    }
    _activityGoals = goals;
    notifyListeners();
    return true;
  }

  void setIsBluetoothOn(bool newIsBluetoothOn) {
    _isBluetoothOn = newIsBluetoothOn;
    notifyListeners();
  }

  Future<bool> setIsChargeAlarmOn(bool enabled) async {
    if (enabled) {
      final granted =
          await BatteryNotificationService.requestNotificationPermission();
      if (!granted) return false;
    }

    _isChargeAlarmOn = enabled;
    await BatteryNotificationService.setEnabled(enabled);
    notifyListeners();
    return true;
  }
}
