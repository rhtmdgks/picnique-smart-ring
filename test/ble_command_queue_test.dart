// BleCommandQueue facade tests. Transaction ordering/timeout/recovery are
// covered by ring_command_queue_test.dart against the fake transport — the
// old MethodChannel-mock tests exercised a code path that no longer exists.

import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ble_command_queue.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('invokeAuto cancellation', () {
    tearDown(BleCommandQueue.clearAutoAbort);

    test('after preemptAutoForManual, invokeAuto throws AUTO_MEASURE_CANCELLED',
        () async {
      await BleCommandQueue.preemptAutoForManual();
      await expectLater(
        BleCommandQueue.invokeAuto<dynamic>('syncSleepNew', {'offset': 0}),
        throwsA(
          isA<PlatformException>().having(
            (e) => e.code,
            'code',
            BleCommandQueue.autoCancelledCode,
          ),
        ),
      );
    });
  });

  group('runWithSessionRetry', () {
    test('retryable code retries with backoff then succeeds', () {
      fakeAsync((async) {
        var attempts = 0;
        String? result;
        BleCommandQueue.runWithSessionRetry<String>(() async {
          attempts++;
          if (attempts < 3) {
            throw PlatformException(code: 'MEASURE_CHANNEL_TIMEOUT');
          }
          return 'ok';
        }).then((v) => result = v);

        async.flushMicrotasks();
        expect(attempts, 1);
        async.elapse(const Duration(milliseconds: 400));
        expect(attempts, 2);
        async.elapse(const Duration(milliseconds: 800));
        expect(attempts, 3);
        expect(result, 'ok');
      });
    });

    test('QUEUE_CLOSED is not retried — session is gone', () {
      fakeAsync((async) {
        var attempts = 0;
        Object? error;
        BleCommandQueue.runWithSessionRetry<void>(() async {
          attempts++;
          throw PlatformException(code: 'QUEUE_CLOSED');
        }).catchError((Object e) {
          error = e;
        });

        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 5));
        expect(attempts, 1);
        expect(
          error,
          isA<PlatformException>()
              .having((e) => e.code, 'code', 'QUEUE_CLOSED'),
        );
      });
    });

    test('SESSION_CHANGED / NOT_CONNECTED are not retried', () {
      for (final code in ['SESSION_CHANGED', 'NOT_CONNECTED']) {
        fakeAsync((async) {
          var attempts = 0;
          BleCommandQueue.runWithSessionRetry<void>(() async {
            attempts++;
            throw PlatformException(code: code);
          }).catchError((Object _) {});
          async.flushMicrotasks();
          async.elapse(const Duration(seconds: 5));
          expect(attempts, 1, reason: '$code must not retry');
        });
      }
    });

    test('maxAttempts exhausted rethrows last error', () {
      fakeAsync((async) {
        var attempts = 0;
        Object? error;
        BleCommandQueue.runWithSessionRetry<void>(
          () async {
            attempts++;
            throw PlatformException(code: 'MEASURE_IN_PROGRESS');
          },
          maxAttempts: 3,
        ).catchError((Object e) {
          error = e;
        });

        async.flushMicrotasks();
        async.elapse(const Duration(milliseconds: 400));
        async.elapse(const Duration(milliseconds: 800));
        async.flushMicrotasks();

        expect(attempts, 3);
        expect(
          error,
          isA<PlatformException>()
              .having((e) => e.code, 'code', 'MEASURE_IN_PROGRESS'),
        );
      });
    });
  });
}
