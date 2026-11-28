import 'package:rwfit_ble/rwfit_ble.dart';

const picniqueRingModel = 'SY-17-A';

String rwfitIdentity(BleDevice device) =>
    (device.uuid?.isNotEmpty ?? false) ? device.uuid! : device.mac;

class RwfitDiscovery {
  final _devices = <String, BleDevice>{};

  void clear() => _devices.clear();

  bool offer(BleDevice device) {
    final identity = rwfitIdentity(device).trim().toLowerCase();
    if (identity.isEmpty) return false;
    final previous = _devices[identity];
    if (previous != null &&
        previous.name == device.name &&
        previous.rssi == device.rssi &&
        previous.mac == device.mac &&
        previous.uuid == device.uuid) {
      return false;
    }
    // Keep the manufacturer's original scan object for native connect.
    _devices[identity] = device;
    return true;
  }

  List<BleDevice> get devices => _devices.values.toList()
    ..sort((a, b) {
      final signal = b.rssi.compareTo(a.rssi);
      if (signal != 0) return signal;
      return rwfitIdentity(a).compareTo(rwfitIdentity(b));
    });
}
