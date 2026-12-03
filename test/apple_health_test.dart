import "package:flutter/widgets.dart" show Key;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:rwfit_ble/rwfit_ble.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/apple_health/ring_apple_health_service.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/apple_health/apple_health_copy.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/apple_health_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';

import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('every supported locale covers every settings state', () {
    expect(appleHealthCopy.length, 11);
    for (final values in appleHealthCopy.values) {
      expect(values.length, AppleHealthText.values.length);
    }
  });
  test(
    'only current ring and granted types, latest valid SDK time; stable identity, no stress or placeholder',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final store = RwfitHistoryStore(db);
      Future<void> record(
        String id,
        String kind,
        List<Map<String, int>> items,
      ) => store.save(
        id,
        SyncResult(
          type: kind,
          data: [
            {'items': items},
          ],
        ),
      );
      await record('MyRing', 'hr', [
        {'time': 100, 'hr': 65},
        {'time': 110, 'hr': 0},
        {'time': 200, 'hr': 77},
      ]);
      await record('other', 'hr', [
        {'time': 133, 'hr': 88},
      ]);
      await record('MyRing', 'bo', [
        {'time': 111, 'bloodOxy': 98},
        {'time': 112, 'bloodOxy': 110},
      ]);
      await record('MyRing', 'pressure', [
        {'time': 120, 'pressure': 55},
      ]);
      final now = DateTime.fromMillisecondsSinceEpoch(150000);
      const both = AppleHealthStatus(true, 'authorized', 'authorized');
      final rows = await RingAppleHealthService.latestSamples(
        db,
        'MyRing',
        both,
        now,
      );
      expect(rows.map((r) => r['value']), [65, 98]);
      expect(rows.first['seconds'], 100);
      expect(rows.toString(), isNot(contains('MyRing')));
      final again = await RingAppleHealthService.latestSamples(
        db,
        'MyRing',
        both,
        now,
      );
      expect(rows, again);
      expect(
        await RingAppleHealthService.latestSamples(
          db,
          'MyRing',
          const AppleHealthStatus(true, 'denied', 'authorized'),
          now,
        ),
        [rows.last],
      );
      expect(
        await RingAppleHealthService.latestSamples(db, 'not-mine', both, now),
        isEmpty,
      );
      await record('MyRing', 'hr', [
        {'time': 100, 'hr': 99},
      ]); // ambiguous simultaneous values
      expect(
        (await RingAppleHealthService.latestSamples(
          db,
          'MyRing',
          both,
          now,
        )).length,
        1,
      );
    },
  );
  const channel = MethodChannel('picnique/apple_health');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  testWidgets(
    'no prompt on open, sheet completion with one denial shows actual per-type result, export requires a tap',
    (t) async {
      final calls = <String>[];
      var responded = false;
      messenger.setMockMethodCallHandler(channel, (c) async {
        calls.add(c.method);
        if (c.method == 'authorize') responded = true;
        return {
          'available': true,
          'hr': responded ? 'authorized' : 'unknown',
          'bo': responded ? 'denied' : 'unknown',
        };
      });
      await t.pumpWidget(
        sh.ShadcnApp(theme: picniqueTheme, home: const AppleHealthScreen()),
      );
      await t.pumpAndSettle();
      expect(calls, ['status']);
      expect(find.byKey(const Key('health-export')), findsNothing);
      await t.tap(find.byKey(const Key('health-connect')));
      await t.pumpAndSettle();
      expect(find.text('허용 안 됨'), findsOneWidget);
      expect(find.byKey(const Key('health-export')), findsOneWidget);
      expect(calls, ['status', 'authorize']);
      await t.tap(find.byKey(const Key('health-export')));
      await t.pumpAndSettle();
      expect(find.text('먼저 내 링을 연결해 주세요.'), findsOneWidget);
      expect(calls, isNot(contains('export')));
    },
  );
  test(
    'export action crosses the native bridge with only the permitted ring sample and sends no raw identifiers',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final store = RwfitHistoryStore(db);
      final session = RwfitSession(store: store);
      RingBackend.rwfit = session;
      addTearDown(() async {
        RingBackend.rwfit = null;
        session.dispose();
        await db.close();
      });
      session.savedDevice = const BleDevice(
        name: 'Test ring',
        mac: '',
        uuid: 'synthetic-ring-key',
        rssi: -55,
      );
      await store.save(
        'synthetic-ring-key',
        SyncResult(
          type: 'bo',
          data: [
            {
              'items': [
                {'time': 100, 'bloodOxy': 97},
              ],
            },
          ],
        ),
      );
      await store.save(
        'other',
        SyncResult(
          type: 'bo',
          data: [
            {
              'items': [
                {'time': 200, 'bloodOxy': 88},
              ],
            },
          ],
        ),
      );
      final exports = <Object?>[];
      messenger.setMockMethodCallHandler(channel, (c) async {
        if (c.method == 'status') {
          return {'available': true, 'hr': 'denied', 'bo': 'authorized'};
        }
        if (c.method == 'export') {
          exports.add(c.arguments);
          return true;
        }
        fail('No prompt or read method should be called');
      });
      final service = const RingAppleHealthService();
      expect(await service.exportLatest(), AppleHealthExport.synced);
      expect(await service.exportLatest(), AppleHealthExport.synced);
      expect(exports.length, 2);
      expect(exports.first, exports.last);
      final sample = (exports.first as List).single as Map;
      expect(sample['kind'], 'bo');
      expect(sample['value'], 97);
      expect(sample['seconds'], 100);
      expect(sample['syncId'], matches(RegExp(r'^[a-f0-9]{64}$')));
      expect(sample.keys.toSet(), {'kind', 'value', 'seconds', 'syncId'});
    },
  );
  testWidgets('unavailable device does not present permissions or export', (
    t,
  ) async {
    messenger.setMockMethodCallHandler(
      channel,
      (c) async => {'available': false},
    );
    await t.pumpWidget(
      sh.ShadcnApp(theme: picniqueTheme, home: const AppleHealthScreen()),
    );
    await t.pumpAndSettle();
    expect(find.text('이 기기에서는 Apple 건강을 사용할 수 없어요.'), findsOneWidget);
    expect(find.byKey(const Key('health-connect')), findsNothing);
    expect(find.byKey(const Key('health-export')), findsNothing);
  });
}
