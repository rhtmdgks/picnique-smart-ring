import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';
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
      sh.ShadcnApp(
        theme: picniqueTheme,
        home: FirmwareUpdateScreen(
          checker: checker,
          session: session,
          backendLabel: 'iOS QRing',
        ),
      ),
    );
    final install = find.widgetWithText(PicAction, '업데이트 설치');
    expect(tester.widget<PicAction>(install).onPressed, isNull);
    await tester.tap(find.text('업데이트 가능 여부 확인'));
    await tester.pump();
    expect(find.text('연결된 반지의 버전을 확인하는 중입니다.'), findsOneWidget);
    pending.complete(
      const FirmwareVersionReport(hardware: 'R03-v2', firmware: '1.0.2'),
    );
    await tester.pumpAndSettle();
    expect(find.text('1.0.2'), findsOneWidget);
    expect(tester.widget<PicAction>(install).onPressed, isNull);
    session.value = Object();
    await tester.pumpAndSettle();
    expect(find.text('1.0.2'), findsNothing);
    expect(find.textContaining('연결이 변경'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    session.dispose();
  });

  testWidgets('RWFit without a configured session fails closed', (
    tester,
  ) async {
    await tester.pumpWidget(
      sh.ShadcnApp(
        theme: picniqueTheme,
        home: FirmwareUpdateScreen.forBackend(isRwfit: true, isIOS: true),
      ),
    );
    expect(find.text('업데이트 가능 여부 확인'), findsNothing);
    expect(tester.widget<PicAction>(find.byType(PicAction)).onPressed, isNull);
  });
}
