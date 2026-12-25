import 'package:flutter_test/flutter_test.dart';
import 'package:rwfit_ble/rwfit_ble.dart';

void main() {
  test('missing status preserves compatibility without making a report', () {
    for (final map in <Map<String, Object?>>[
      {},
      {'dataType': 1},
      {'dataType': 1, 'isSuccess': null, 'errorCode': null},
    ]) {
      final result = RealtimeMeasureResult.fromMap(map);
      expect(result.isSuccess, isTrue);
      expect(result.errorCode, 0);
      expect(result.reportedSuccess, isNull);
      expect(result.reportedCode, isNull);
    }
  });
  test('explicit zero and untyped reported code are distinct', () {
    expect(const RealtimeMeasureResult(isSuccess: true).reportedCode, isNull);
    expect(
      const RealtimeMeasureResult(isSuccess: true, errorCode: 0).reportedCode,
      0,
    );
    final ok = RealtimeMeasureResult.fromMap({
      'dataType': 1,
      'isSuccess': true,
      'errorCode': 0,
    });
    expect(ok.type, HealthType.hr);
    expect(ok.reportedSuccess, isTrue);
    expect(ok.reportedCode, 0);
    final untyped = RealtimeMeasureResult.fromMap({'reportedCode': 4});
    expect(untyped.type, isNull);
    expect(untyped.isSuccess, isTrue);
    expect(untyped.reportedSuccess, isNull);
    expect(untyped.reportedCode, 4);
  });
  test('explicit native integer boolean flags retain status and code', () {
    final ok = RealtimeMeasureResult.fromMap({
      'dataType': 1, 'isSuccess': 1, 'errorCode': 0,
    });
    expect(ok.type, HealthType.hr);
    expect(ok.isSuccess, isTrue);
    expect(ok.reportedSuccess, isTrue);
    expect(ok.reportedCode, 0);
    for (final invalid in [0, 2, '1', 1.0]) {
      final result = RealtimeMeasureResult.fromMap({
        'dataType': 1, 'isSuccess': invalid, 'errorCode': 0,
      });
      expect(result.isSuccess, isFalse);
      expect(result.reportedSuccess, invalid == 0 ? isFalse : isNull);
    }
  });
  test('malformed values are not reported as status or metric', () {
    final result = RealtimeMeasureResult.fromMap({
      'dataType': 1.5,
      'isSuccess': 'true',
      'errorCode': 0.5,
    });
    expect(result.type, isNull);
    expect(result.reportedSuccess, isNull);
    expect(result.reportedCode, isNull);
  });
}
