import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_discovery.dart';
import 'package:rwfit_ble/rwfit_ble.dart';

void main() {
  test('SY17A and SY17B both remain discoverable and selectable', () {
    final result = RwfitDiscovery();
    const a = BleDevice(name: 'SY17A', mac: '', uuid: 'first', rssi: -70);
    const b = BleDevice(name: 'SY17B', mac: '', uuid: 'second', rssi: -60);
    expect(result.offer(a), isTrue);
    expect(result.offer(b), isTrue);
    expect(result.devices, [b, a]);
  });
  test('unknown or blank advertised name is not treated as a model filter', () {
    final result = RwfitDiscovery();
    const ring = BleDevice(name: '', mac: '', uuid: 'abc', rssi: -64);
    expect(result.offer(ring), isTrue);
    expect(result.devices.single, same(ring));
    expect(result.offer(ring), isFalse);
    expect(
      result.offer(const BleDevice(name: 'SY-17-A', mac: '', rssi: -42)),
      isFalse,
    );
  });

  test(
    'prefer UUID and deduplicate case-insensitively without changing native data',
    () {
      final result = RwfitDiscovery();
      const first = BleDevice(name: 'Ring', mac: '', uuid: 'ABC', rssi: -66);
      const next = BleDevice(
        name: 'Ring',
        mac: 'different',
        uuid: 'abc',
        rssi: -44,
      );
      result.offer(first);
      result.offer(next);
      expect(result.devices, [next]);
      expect(result.devices.single.toMap(), next.toMap());
    },
  );

  test(
    'Android MAC fallback, strongest first, and reset between scan sessions',
    () {
      final result = RwfitDiscovery();
      const weak = BleDevice(name: 'SY-17-A', mac: '02', rssi: -80);
      const strong = BleDevice(name: 'unknown', mac: '01', rssi: -42);
      result.offer(weak);
      result.offer(strong);
      expect(result.devices, [strong, weak]);
      result.clear();
      expect(result.devices, isEmpty);
    },
  );
}
