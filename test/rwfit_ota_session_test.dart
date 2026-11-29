import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwfit_ble/rwfit_ble.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_ota.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_session.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/firmware_update_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_session_arbiter.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';
import 'rwfit_ota_test.dart' show FakeCatalog, MemoryJournal, base, updated;

void main() {
  testWidgets(
    'RWFit settings route, SDK 0.0.10 channels, exclusion and verified reconnect',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      SharedPreferences.setMockInitialValues({});
      final s = RwfitSession(
        store: RwfitHistoryStore(db),
        otaCatalog: FakeCatalog(),
        otaJournal: MemoryJournal(),
      );
      RingBackend.rwfit = s;
      final messenger = tester.binding.defaultBinaryMessenger;
      const rpc = MethodChannel('rwfit_ble/methods'),
          events = MethodChannel('rwfit_ble/events'),
          backend = MethodChannel('picnique/backend');
      const codec = StandardMethodCodec();
      messenger.setMockMethodCallHandler(events, (_) async => null);
      messenger.setMockMethodCallHandler(
        backend,
        (c) async => c.method == 'rwfitOtaAvailable',
      );
      var version = base.deviceNo;
      final commands = <String>[];
      messenger.setMockMethodCallHandler(rpc, (call) async {
        commands.add(call.method);
        return {
          'code': 0,
          'connected': false,
          'power': 75,
          'deviceClazz': base.deviceClazz,
          'deviceNo': version,
        };
      });
      Future<void> emit(
        String event, [
        Map<String, dynamic> args = const {},
      ]) async {
        await messenger.handlePlatformMessage(
          events.name,
          codec.encodeSuccessEnvelope({'event': 'rwfit:$event', ...args}),
          (_) {},
        );
        await tester.pump();
      }

      const d = BleDevice(
        name: 'not-the-model',
        mac: 'f0:00:00:00:00:01',
        rssi: -55,
      );
      final pair = s.connect(d);
      await tester.pump();
      await emit('functionMenu', d.toMap());
      await pair;
      await tester.pumpWidget(
        sh.ShadcnApp(
          theme: picniqueTheme,
          home: FirmwareUpdateScreen.forBackend(isRwfit: true, isIOS: false),
        ),
      );
      await tester.tap(find.text('공식 업데이트 확인'));
      await tester.pump();
      await tester.pump();
      expect(s.ota.phase, OtaPhase.available);
      // A native reconnect can begin before a disconnect event reaches Dart.
      // Old capability data must not arm installation on the next connection.
      await emit('connectState', {'state': 'connecting', 'mac': d.mac});
      await emit('connectState', {'state': 'connected', 'mac': d.mac});
      expect(s.ready, isFalse);
      await emit('functionMenu', d.toMap());
      expect(s.ota.fresh, isFalse);
      expect(find.byKey(const Key('ota-install')), findsNothing);
      // A different peer reporting ready invalidates cached identity too.
      await emit('functionMenu', {'mac': 'f0:00:00:00:00:02'});
      expect(s.ready, isFalse);
      await emit('functionMenu', d.toMap());
      await tester.tap(find.text('공식 업데이트 확인'));
      await tester.pump();
      expect(s.ota.phase, OtaPhase.available);
      await tester.tap(find.byKey(const Key('ota-install')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('ota-confirm')));
      await tester.pump();
      expect(commands.where((c) => c == 'ringOta'), hasLength(1));
      expect(RingSessionArbiter.instance.mode, RingSessionMode.firmwareUpdate);
      await expectLater(s.scan(), throwsStateError);
      await expectLater(s.connect(d), throwsStateError);
      await expectLater(s.measure(RealtimeMetric.hr), throwsStateError);
      await expectLater(s.syncHistory(), throwsStateError);
      await expectLater(s.reconnectSaved(), throwsStateError);
      await expectLater(s.disconnect(), throwsStateError);
      await expectLater(s.forgetBinding(), throwsStateError);
      await expectLater(s.readMonitoring(), throwsStateError);
      expect(s.canRefreshHistory, isFalse);
      await emit('touchEvent', {'action': 'singleTap'});
      expect(s.singleTaps, 0);
      await emit('otaProgress', {'progress': 1.0});
      expect(s.ota.phase, OtaPhase.transferring);
      await emit('connectState', {'state': 'disconnected', 'mac': d.mac});
      await tester.pump(const Duration(seconds: 3));
      expect(commands.contains('reconnectDevice'), isFalse);
      await emit('otaFinish');
      expect(s.ota.phase, OtaPhase.verifying);
      await emit('functionMenu', {'name': 'wrong', 'mac': 'x'});
      expect(s.ready, isFalse);
      version = updated.deviceNo;
      await emit('functionMenu', d.toMap());
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      expect(s.ota.phase, OtaPhase.installed);
      for (var i = 0; i < 10 && s.ota.active; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(s.busy, isFalse);
      expect(RingSessionArbiter.instance.backgroundOpsAllowed, isTrue);
      await tester.pumpWidget(const SizedBox());
      s.dispose();
      RingBackend.rwfit = null;
      await db.close();
    },
  );
}
