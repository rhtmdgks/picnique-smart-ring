import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
// Directly implement the existing transitive platform interface to test the
// real route without loading any web content.
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/ring_display_name.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/ring.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/catholic_info_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/setting/ring_status_card.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';

class _TestPlatform extends WebViewPlatform {
  final List<Uri> urls = [];

  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) => _TestController(params, urls);

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) => _TestWidget(params);
}

class _TestController extends PlatformWebViewController {
  _TestController(PlatformWebViewControllerCreationParams params, this.urls)
    : super.implementation(params);
  final List<Uri> urls;

  @override
  Future<void> setJavaScriptMode(JavaScriptMode javaScriptMode) async {}

  @override
  Future<void> loadRequest(LoadRequestParams params) async {
    urls.add(params.uri);
  }
}

class _TestWidget extends PlatformWebViewWidget {
  _TestWidget(PlatformWebViewWidgetCreationParams params)
    : super.implementation(params);

  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  test('brand alias applies only to requested model', () {
    expect(ringDisplayName('SY17-B'), 'ROSA0.40');
    expect(ringDisplayName(' sy17-b '), 'ROSA0.40');
    expect(ringDisplayName('ROSA0.40'), 'ROSA0.40');
    expect(ringDisplayName('SY-17-A'), 'SY-17-A');
    expect(ringDisplayName('Other SY17-B'), 'Other SY17-B');
    expect(ringDisplayName(''), '');
  });

  testWidgets('connected card retains raw name and displays ROSA0.40', (
    tester,
  ) async {
    final ring = Ring()
      ..setName('SY17-B')
      ..setAddress('synthetic-identity')
      ..setIsConnected(true);
    addTearDown(ring.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<Ring>.value(
        value: ring,
        child: sh.ShadcnApp(theme: picniqueTheme, home: const RingStatusCard()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ROSA0.40'), findsOneWidget);
    expect(find.text('SY17-B'), findsNothing);
    expect(ring.name, 'SY17-B');
    expect(ring.address, 'synthetic-identity');
  });

  testWidgets('Catholic resource opens exact supplied URL and keeps old link', (
    tester,
  ) async {
    final platform = _TestPlatform();
    WebViewPlatform.instance = platform;
    await tester.pumpWidget(
      sh.ShadcnApp(theme: picniqueTheme, home: const CatholicInfoScreen()),
    );
    await tester.pumpAndSettle();
    final old = find.text('거룩한 독서');
    final link = find.text('말씀을 먹어라');
    await tester.scrollUntilVisible(link, 160);
    expect(old, findsOneWidget);
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(
      platform.urls.single.toString(),
      'https://youtube.com/@kim_inho?si=_oEVHbXn0f_HFnS4',
    );
  });
}
