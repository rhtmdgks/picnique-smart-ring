import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_session.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/monitoring_setting_screen.dart';
import 'package:rwfit_ble/rwfit_ble.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'normalizes intervals, preserves schedules and confirms HR selection',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final session = RwfitSession(store: RwfitHistoryStore(db));
      RingBackend.rwfit = session;
      addTearDown(() async {
        RingBackend.rwfit = null;
        session.dispose();
        await db.close();
      });
      final messenger = tester.binding.defaultBinaryMessenger;
      const events = MethodChannel('rwfit_ble/events');
      const commands = MethodChannel('rwfit_ble/methods');
      const codec = StandardMethodCodec();
      messenger.setMockMethodCallHandler(events, (_) async => null);
      final configs = <String, TimedConfig>{
        'HeartRate': const TimedConfig(
          isOpen: true,
          duration: 30,
          startHour: 7,
        ),
        'BloodOxygen': const TimedConfig(
          isOpen: false,
          duration: 5,
          endHour: 21,
        ),
        'Stress': const TimedConfig(isOpen: true, duration: 10, startMin: 12),
      };
      final writes = <String>[];
      var rejectHeartWrite = false;
      messenger.setMockMethodCallHandler(commands, (call) async {
        if (call.method.startsWith('getTimed')) {
          return {'code': 0, ...configs[call.method.substring(8)]!.toMap()};
        }
        if (call.method.startsWith('setTimed')) {
          final kind = call.method.substring(8);
          writes.add(kind);
          if (!(kind == 'HeartRate' && rejectHeartWrite)) {
            configs[kind] = TimedConfig.fromMap(call.arguments as Map);
          }
        }
        return {'code': 0, 'connected': false, 'power': 80};
      });
      const device = BleDevice(name: 'test', mac: 'test-address', rssi: -60);
      final paired = session.connect(device);
      await tester.pump();
      await messenger.handlePlatformMessage(
        events.name,
        codec.encodeSuccessEnvelope({
          'event': 'rwfit:functionMenu',
          'name': device.name,
          'mac': device.mac,
        }),
        (_) {},
      );
      await tester.pump();
      await paired;

      await tester.pumpWidget(
        const MaterialApp(home: MonitoringSettingScreen()),
      );
      await tester.pumpAndSettle();
      expect(configs.values.map((c) => c.duration), everyElement(60));
      expect(configs['HeartRate']!.startHour, 7);
      expect(configs['BloodOxygen']!.endHour, 21);
      expect(configs['BloodOxygen']!.isOpen, isFalse);
      expect(configs['Stress']!.startMin, 12);

      final dropdown = find.byKey(const Key('rwfit-heart-rate-interval'));
      expect(tester.widget<DropdownButton<int>>(dropdown).value, 60);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('30분').last);
      await tester.pumpAndSettle();
      expect(tester.widget<DropdownButton<int>>(dropdown).value, 30);
      expect(configs['HeartRate']!.duration, 30);
      expect(configs['BloodOxygen']!.duration, 60);
      expect(configs['Stress']!.duration, 60);

      final before = writes.length;
      expect((await session.readMonitoring())['hr']!.duration, 30);
      expect(writes.length, before); // reload keeps the confirmed choice
      expect(
        () => session.setHeartRateMonitoringInterval(5),
        throwsArgumentError,
      );
      rejectHeartWrite = true;
      await expectLater(
        session.setHeartRateMonitoringInterval(60),
        throwsStateError,
      );
      expect((await session.readMonitoring())['hr']!.duration, 30);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
