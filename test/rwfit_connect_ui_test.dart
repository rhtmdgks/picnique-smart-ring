import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/ring.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_session.dart';

void main() {
  testWidgets(
    'connection screen auto-starts SDK scan and shows device events',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final session = RwfitSession(store: RwfitHistoryStore(db));
      final messenger = tester.binding.defaultBinaryMessenger;
      const rpc = MethodChannel('rwfit_ble/methods');
      const events = MethodChannel('rwfit_ble/events');
      const codec = StandardMethodCodec();
      const backend = MethodChannel('picnique/backend');
      final calls = <String>[];
      var readinessChecks = 0;
      messenger.setMockMethodCallHandler(backend, (call) async {
        calls.add(call.method);
        return ++readinessChecks == 1 ? 'unknown' : 'on';
      });
      messenger.setMockMethodCallHandler(events, (call) async {
        calls.add('events:${call.method}');
        return null;
      });
      messenger.setMockMethodCallHandler(rpc, (call) async {
        calls.add(call.method);
        return {'code': 0};
      });
      RingBackend.rwfit = session;
      final ring = Ring();
      addTearDown(() {
        ring.dispose();
        RingBackend.rwfit = null;
      });
      final showScan = ValueNotifier(true);
      await tester.pumpWidget(
        ChangeNotifierProvider<Ring>.value(
          value: ring,
          child: sh.ShadcnApp(
            theme: picniqueTheme,
            home: Consumer<Ring>(
              builder: (context, _, child) => ValueListenableBuilder<bool>(
                valueListenable: showScan,
                builder: (context, show, child) =>
                    show ? RwfitScreen(session: session) : const SizedBox(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(calls, ['events:listen', 'initSDK', 'rwfitBluetoothState']);
      await tester.pump(const Duration(milliseconds: 200));
      expect(calls, [
        'events:listen',
        'initSDK',
        'rwfitBluetoothState',
        'rwfitBluetoothState',
        'startScan',
      ]);
      expect(find.text('스마트링 연결'), findsOneWidget);
      expect(find.textContaining('지원 모델'), findsNothing);
      await messenger.handlePlatformMessage(
        events.name,
        codec.encodeSuccessEnvelope({
          'event': 'rwfit:scanResult',
          'name': 'Ring test name',
          'uuid': 'synthetic-private-key',
          'rssi': -60,
        }),
        (_) {},
      );
      await tester.pump();
      expect(find.text('Ring test name'), findsOneWidget);
      expect(find.text('synthetic-private-key'), findsNothing);

      await messenger.handlePlatformMessage(
        events.name,
        codec.encodeSuccessEnvelope({
          'event': 'rwfit:scanResult',
          'name': 'SY17-B',
          'uuid': 'synthetic-rosa-identity',
          'rssi': -50,
        }),
        (_) {},
      );
      await tester.pump();
      expect(find.text('ROSA0.40'), findsOneWidget);
      expect(find.text('SY17-B'), findsNothing);
      expect(session.devices.any((d) =>
          d.name == 'SY17-B' && d.uuid == 'synthetic-rosa-identity'), isTrue);
      expect(find.text('Ring test name'), findsOneWidget);

      showScan.value = false;
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(calls.where((m) => m == 'stopScan'), hasLength(1));
      expect(calls, isNot(contains('disconnect')));
      session.dispose();
      await tester.pump();
      await db.close();
    },
  );
}
