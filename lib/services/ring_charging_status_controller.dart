import 'ring_charging_live_activity.dart';

typedef PublishCharging = Future<void> Function(int percentage, String name);

/// A wake/render state machine, not a BLE reader. Only fresh, current-link
/// native observations enter. The connection token must change each epoch.
class RingChargingStatusController {
  RingChargingStatusController({
    PublishCharging? publish,
    Future<void> Function()? end,
  }) : _publish = publish ?? _defaultPublish,
       _end = end ?? RingChargingLiveActivity.end;

  final PublishCharging _publish;
  final Future<void> Function() _end;
  Object? _link;
  bool? _charging;
  Future<void> _tail = Future<void>.value();

  static Future<void> _defaultPublish(int battery, String ringName) =>
      RingChargingLiveActivity.sync(
        isCharging: true,
        battery: battery,
        isConnected: true,
        ringName: ringName,
      );

  Future<void> _queue(Future<void> Function() action) {
    final pending = _tail.then((_) => action());
    _tail = pending.catchError((Object _) {});
    return pending;
  }

  Future<void> attach(Object link) {
    if (identical(_link, link)) return _tail;
    _link = link;
    _charging = null;
    return _queue(_end);
  }

  Future<void> observe({
    required Object link,
    required bool? isCharging,
    required int? battery,
    String? ringName,
  }) {
    if (!identical(_link, link) || isCharging == null) return _tail;
    if (!isCharging) {
      if (_charging == false) return _tail;
      _charging = false;
      return _queue(() {
        if (!identical(_link, link)) return Future<void>.value();
        return _end();
      });
    }
    if (battery == null || battery < 0 || battery > 100) return _tail;
    _charging = true;
    final safeName = ringName?.trim();
    return _queue(() {
      if (!identical(_link, link) || _charging != true) {
        return Future<void>.value();
      }
      return _publish(
        battery,
        safeName == null || safeName.isEmpty ? '스마트링' : safeName,
      );
    });
  }

  Future<void> disconnect(Object link) {
    if (!identical(_link, link)) return _tail;
    _link = null;
    _charging = null;
    return _queue(_end);
  }
}
