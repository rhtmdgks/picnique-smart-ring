import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_ota_catalog.dart';

void main() {
  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('ota-fake-bytes-');
  });
  tearDown(() async {
    await dir.delete(recursive: true);
  });
  OtaRelease sample({String name = 'test.bin', String? hash}) => (
    model: 'TEST',
    version: '1.2.3',
    url: Uri.https('ruiwo168.com', '/fixtures/$name'),
    bytes: 3,
    sha256: hash,
    md5: null,
  );
  test(
    'opaque hash-checked vendor package keeps type, never unzips or renames ZIP to BIN',
    () async {
      final fixture = sample(
        name: 'nordic.ZIP',
        hash:
            'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      final progress = <double>[];
      final path = await stageOtaPackage(
        dir,
        fixture,
        Stream.fromIterable([
          [97],
          [98, 99],
        ]),
        -1,
        progress.add,
      );
      expect(path, endsWith('/update.zip'));
      expect(await File(path).readAsBytes(), [97, 98, 99]);
      expect(progress, [1 / 3, 1]);
      expect(await File('${dir.path}/update.part').exists(), isFalse);
    },
  );
  test(
    'rejects header/short/overlong/digest mismatch, deletes partial data',
    () async {
      for (final scenario in [
        (bytes: [1, 2, 3], declared: 8, hash: null as String?),
        (bytes: [1, 2], declared: -1, hash: null as String?),
        (bytes: [1, 2, 3, 4], declared: -1, hash: null as String?),
        (bytes: [1, 2, 3], declared: 3, hash: '0' * 64),
      ]) {
        await expectLater(
          stageOtaPackage(
            dir,
            sample(hash: scenario.hash),
            Stream.value(scenario.bytes),
            scenario.declared,
            (_) {},
          ),
          throwsFormatException,
        );
        expect(await dir.list().toList(), isEmpty);
      }
    },
  );
}
