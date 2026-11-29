import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwfit_ble/rwfit_ble.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_ota.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_ota_catalog.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/rwfit_ota_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';

const base = FirmwareInfo(
  deviceClazz: 'TEST-MODEL',
  deviceNo: '2.9.0',
  uiVersion: '',
);
const updated = FirmwareInfo(
  deviceClazz: 'TEST-MODEL',
  deviceNo: '2.10.0',
  uiVersion: '',
);
final release = (
  model: base.deviceClazz,
  version: updated.deviceNo,
  url: Uri.https('ruiwo168.com', '/fixture.bin'),
  bytes: 3,
  sha256: null as String?,
  md5: null as String?,
);

class FakeNative implements OtaPort {
  @override
  OtaLink? link = (id: 'fake-ring', epoch: 1);
  @override
  bool foreground = true;
  var locked = false,
      isolated = false,
      available = true,
      allowTake = true,
      starts = 0,
      level = 80;
  FirmwareInfo info = base;
  final p = StreamController<double>.broadcast(sync: true);
  final f = StreamController<OtaResult>.broadcast(sync: true);
  Future<void> Function()? onRecover;
  Future<void> Function()? onStart;
  @override
  bool take({required bool recovery}) {
    if (locked || !allowTake || (!recovery && isolated)) return false;
    locked = true;
    return true;
  }

  @override
  void release({required bool quarantine}) {
    locked = false;
    isolated = quarantine;
  }

  @override
  Future<FirmwareInfo> firmware() async => info;
  @override
  Future<int> power() async => level;
  @override
  Future<bool> supported() async => available;
  @override
  Stream<double> get progress => p.stream;
  @override
  Stream<OtaResult> get finish => f.stream;
  @override
  Future<void> start(String path) async {
    expect(path, '/fixture-only/update.bin');
    expect(f.hasListener && p.hasListener && locked, isTrue);
    starts++;
    await onStart?.call();
  }

  @override
  Future<void> recover(
    String id,
    int? epoch, {
    required bool mayReconnect,
  }) async {
    await onRecover?.call();
  }
}

class FakeCatalog implements OtaCatalog {
  OtaRelease? candidate = release;
  int downloads = 0, cleanups = 0;
  Future<void> Function()? afterDownload;
  @override
  Future<OtaRelease?> lookup(String m, String c) async => candidate;
  @override
  Future<String> download(OtaRelease r, void Function(double) progress) async {
    downloads++;
    progress(.5);
    progress(1.0);
    await afterDownload?.call();
    return '/fixture-only/update.bin';
  }

  @override
  Future<void> discard() async {
    cleanups++;
  }
}

class MemoryJournal implements OtaJournal {
  OtaPending? entry;
  bool failWrite = false;
  @override
  Future<OtaPending?> read() async => entry;
  @override
  Future<void> write(OtaPending e) async {
    if (failWrite) throw StateError('disk full');
    entry = e;
  }

  @override
  Future<void> clear() async {
    entry = null;
  }
}

void main() {
  late FakeNative port;
  late FakeCatalog cat;
  late MemoryJournal journal;
  late RwfitOta ota;
  setUp(() {
    port = FakeNative();
    cat = FakeCatalog();
    journal = MemoryJournal();
    ota = RwfitOta(
      port,
      catalog: cat,
      journal: journal,
      transferDeadline: const Duration(milliseconds: 100),
    );
  });
  tearDown(() async {
    await port.p.close();
    await port.f.close();
    ota.dispose();
  });
  void successfulReboot() {
    port.onRecover = () async {
      port.link = (id: 'fake-ring', epoch: 2);
      port.info = updated;
    };
  }

  test(
    'trusted catalog sorts numeric versions and rejects conflicting or unsafe packages',
    () {
      Map<String, Object> row(String version) => {
        'deviceModel': base.deviceClazz,
        'toVersion': version,
        'size': 3,
        'downloadUrl': 'https://ruiwo168.com/$version.bin',
      };
      OtaRelease? select(List<Map> rows) => selectOtaRelease(
        base.deviceClazz,
        base.deviceNo,
        {'code': 0, 'data': rows},
      );
      expect(
        select([row('2.8.9'), row('2.10.0'), row('2.9.2')])?.version,
        '2.10.0',
      );
      expect(select([row('2.8.9'), row('2.9.0')]), isNull);
      for (final extra in [
        {'downloadUrl': 'http://ruiwo168.com/file.bin'},
        {'downloadUrl': 'https://x.ruiwo168.com/file.bin'},
        {'downloadUrl': 'https://ruiwo168.com:3000/file.bin'},
        {'downloadUrl': 'https://name@ruiwo168.com/file.bin'},
        {'downloadUrl': 'https://ruiwo168.com/file.exe'},
        {'size': 33554433},
        {'size': 0},
        {'sha256': 'na'},
        {'deviceModel': 'OTHER'},
        {'toVersion': '2.10'},
        {'toVersion': '2.10.0-beta'},
      ]) {
        expect(
          () => select([
            {...row('2.10.0'), ...extra},
          ]),
          throwsFormatException,
          reason: '$extra',
        );
      }
      expect(
        () => select([
          row('2.10.0'),
          {...row('2.10.0'), 'size': 2},
        ]),
        throwsFormatException,
      );
    },
  );
  test(
    'subscribes before launch; acceptance, late 100% and terminal are not proof of installed firmware',
    () async {
      await ota.check();
      expect(ota.phase, OtaPhase.available);
      final readback = Completer<void>();
      port.onRecover = () async {
        await readback.future;
        port.link = (id: 'fake-ring', epoch: 2);
        port.info = updated;
      };
      final install = ota.install();
      await Future<void>.delayed(Duration.zero);
      expect(port.starts, 1);
      expect(journal.entry?.id, 'fake-ring');
      expect(ota.phase, OtaPhase.transferring);
      port.p.add(.8);
      port.p.add(.2);
      port.p.add(double.nan);
      expect(ota.fraction, .8);
      port.p.add(1);
      await Future<void>.delayed(Duration.zero);
      expect(ota.phase, OtaPhase.transferring);
      await ota.install();
      expect(port.starts, 1);
      port.f.add(const OtaResult(success: true));
      await Future<void>.delayed(Duration.zero);
      expect(ota.phase, OtaPhase.verifying);
      expect(port.locked, isTrue);
      readback.complete();
      await install;
      expect(ota.phase, OtaPhase.installed);
      expect(ota.current?.deviceNo, '2.10.0');
      expect(journal.entry, isNull);
      expect(port.isolated, isFalse);
      expect(cat.cleanups, 1);
    },
  );
  test(
    'synchronous finish during start is captured; stale pre-start finish ignored',
    () async {
      port.f.add(const OtaResult(success: true));
      await ota.check();
      port.onStart = () async {
        port.f.add(const OtaResult(success: true));
      };
      successfulReboot();
      await ota.install();
      expect(ota.phase, OtaPhase.installed);
    },
  );
  test(
    'wrong ring, wrong version or same pre-reboot session cannot complete',
    () async {
      await ota.check();
      port.onStart = () async {
        port.f.add(const OtaResult(success: true));
      };
      port.info = base;
      port.onRecover = () async {
        port.link = (id: 'wrong', epoch: 2);
        port.info = updated;
      };
      await ota.install();
      expect(ota.phase, OtaPhase.uncertain);
      expect(port.isolated, isTrue);
      port.link = (id: 'fake-ring', epoch: 1);
      port.onRecover = null;
      await ota.verifyPending();
      expect(ota.phase, OtaPhase.uncertain);
      port.link = (id: 'fake-ring', epoch: 3);
      port.info = base;
      await ota.verifyPending();
      expect(ota.phase, OtaPhase.uncertain);
      port.info = updated;
      await ota.verifyPending();
      expect(ota.phase, OtaPhase.installed);
      expect(port.starts, 1);
    },
  );
  test(
    'missing callback quarantines and survives restart, late event does not reflash',
    () async {
      await ota.check();
      await ota.install();
      expect(ota.phase, OtaPhase.uncertain);
      expect(cat.cleanups, 0);
      port.f.add(const OtaResult(success: true));
      await ota.check();
      await ota.install();
      expect(port.starts, 1);
      final restored = RwfitOta(port, catalog: cat, journal: journal);
      await restored.restore();
      expect(restored.recoveryOnly, isTrue);
      await restored.install();
      successfulReboot();
      await restored.verifyPending();
      expect(restored.phase, OtaPhase.installed);
      expect(port.starts, 1);
      restored.dispose();
    },
  );
  test(
    'explicit SDK failure is visible; fresh old-version read resolves a known failed session',
    () async {
      await ota.check();
      port.onStart = () async {
        port.f.add(const OtaResult(success: false, code: 4));
      };
      await ota.install();
      expect(ota.phase, OtaPhase.rejected);
      expect(ota.sdkCode, 4);
      expect(port.isolated, isTrue);
      port.link = (id: 'fake-ring', epoch: 2);
      await ota.verifyPending();
      expect(ota.phase, OtaPhase.rejected);
      expect(ota.recoveryOnly, isFalse);
      expect(port.starts, 1);
    },
  );
  test(
    'native unsupported, low battery, journal failure and swapped link never flash',
    () async {
      port.available = false;
      await ota.check();
      expect(ota.phase, OtaPhase.unavailable);
      await ota.install();
      port.available = true;
      await ota.check();
      port.level = 49;
      await ota.install();
      expect(ota.phase, OtaPhase.lowBattery);
      expect(cat.downloads, 0);
      port.level = 50;
      await ota.check();
      journal.failWrite = true;
      await ota.install();
      expect(ota.phase, OtaPhase.error);
      journal.failWrite = false;
      await ota.check();
      cat.afterDownload = () async {
        port.link = (id: 'replacement', epoch: 2);
      };
      await ota.install();
      expect(ota.phase, OtaPhase.error);
      expect(port.starts, 0);
      expect(journal.entry, isNull);
    },
  );
  testWidgets(
    'visible lookup, separate confirmation/cancel, actual download and provisional visual progress',
    (tester) async {
      final links = ChangeNotifier();
      await tester.pumpWidget(
        sh.ShadcnApp(
          theme: picniqueTheme,
          home: RwfitOtaScreen(ota: ota, linkChanges: links),
        ),
      );
      await tester.tap(find.text('공식 업데이트 확인'));
      await tester.pumpAndSettle();
      expect(find.text('2.10.0'), findsOneWidget);
      await tester.tap(find.byKey(const Key('ota-install')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(port.starts, 0);
      await tester.tap(find.byKey(const Key('ota-install')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ota-confirm')));
      await tester.pump();
      expect(ota.phase, OtaPhase.transferring);
      port.p.add(.73);
      await tester.pump();
      expect(find.text('73%'), findsOneWidget);
      successfulReboot();
      port.f.add(const OtaResult(success: true));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(ota.phase, OtaPhase.installed);
      expect(find.text('새 펌웨어 버전을 확인했어요.'), findsOneWidget);
      links.dispose();
    },
  );
}
