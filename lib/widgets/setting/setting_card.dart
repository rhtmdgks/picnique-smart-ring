import '../../integrations/rwfit/ring_backend.dart';
import '../../l10n/diagnostic_copy.dart';
import '../../screens/diagnostic_screen.dart';
import 'package:flutter/foundation.dart';

import '../../screens/apple_health_screen.dart';
import 'ring_battery_alert_row.dart';
import '../picnique_ui.dart';
import '../../l10n/picnique_locale.dart';

import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/firmware_update_screen.dart';

class SettingCard extends StatelessWidget {
  const SettingCard({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _SettingsGroup(
        heading: '기기 관리',
        children: [
          PicRow(
            '건강 모니터링 설정',
            inset: 12,
            icon: sh.LucideIcons.heartPulse,
            onPressed: () =>
                Navigator.pushNamed(context, '/monitoring-setting'),
          ),
          if (RingBackend.isRwfit)
            PicRow(
              DiagnosticCopy.of(context).title,
              inset: 12,
              icon: sh.LucideIcons.activity,
              onPressed: () => Navigator.of(context).push(
                PicRoute<void>(builder: (_) => const DiagnosticScreen()),
              ),
            ),
          const RingBatteryAlertRow(),
          if (defaultTargetPlatform == TargetPlatform.iOS)
            PicRow(
              'Apple 건강',
              inset: 12,
              icon: sh.LucideIcons.heartPulse,
              onPressed: () => Navigator.of(
                context,
              ).push(PicRoute<void>(builder: (_) => const AppleHealthScreen())),
            ),
          PicRow(
            '펌웨어 업데이트',
            inset: 12,
            icon: sh.LucideIcons.download,
            onPressed: () =>
                Navigator.pushNamed(context, FirmwareUpdateScreen.routeName),
          ),
        ],
      ),
      const SizedBox(height: 22),
      _SettingsGroup(
        heading: '앱 관리',
        children: [
          PicRow(
            '시스템 설정',
            inset: 12,
            icon: sh.LucideIcons.settings,
            onPressed: () => Navigator.pushNamed(context, '/system-setting'),
          ),
        ],
      ),
    ],
  );
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.heading, required this.children});

  final String heading;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Semantics(
          header: true,
          child: LocalText(
            heading,
            style: rowStyle.copyWith(
              color: accentColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
      PicPanel(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                const Padding(
                  padding: EdgeInsets.only(left: 47, right: 12),
                  child: sh.Divider(),
                ),
              children[i],
            ],
          ],
        ),
      ),
    ],
  );
}
