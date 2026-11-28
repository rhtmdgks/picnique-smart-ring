import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/firmware_update_check.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/firmware_update_screen.dart';

void main() {
  testWidgets('read-only check, install disabled and stale versions hidden', (
    tester,
  ) async {
    final session = ValueNotifier<Object?>(Object());
    final pending = Completer<FirmwareVersionReport>();
    final checker = FirmwareUpdateCheck(
      supported: true,
      currentSession: () => session.value,
      readVersions: () => pending.future,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: FirmwareUpdateScreen(
          checker: checker,
          session: session,
          backendLabel: 'iOS QRing',
        ),
      ),
    );
    final install = find.widgetWithText(FilledButton, '업데이트 설치');
    expect(tester.widget<FilledButton>(install).onPressed, isNull);
    await tester.tap(find.text('업데이트 가능 여부 확인'));
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    pending.complete(
      const FirmwareVersionReport(hardware: 'R03-v2', firmware: '1.0.2'),
    );
    await tester.pumpAndSettle();
    expect(find.text('1.0.2'), findsOneWidget);
    expect(tester.widget<FilledButton>(install).onPressed, isNull);
    session.value = Object();
    await tester.pumpAndSettle();
    expect(find.text('1.0.2'), findsNothing);
    expect(find.textContaining('연결이 변경'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    session.dispose();
  });

  testWidgets('RWFit has no check or enabled install', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: FirmwareUpdateScreen.forBackend(isRwfit: true, isIOS: true),
      ),
    );
    expect(find.text('업데이트 가능 여부 확인'), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
  });
}
