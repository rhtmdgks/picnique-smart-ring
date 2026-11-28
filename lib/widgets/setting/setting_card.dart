import '../picnique_ui.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/ring.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/user_setting.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/firmware_update_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/services/battery_notification_service.dart';
import 'package:provider/provider.dart';

class SettingCard extends StatelessWidget {
  const SettingCard({super.key});

  Future<void> _toggleChargeAlarm(BuildContext context) async {
    final userSetting = context.read<UserSetting>();
    final next = !userSetting.isChargeAlarmOn;
    final ok = await userSetting.setIsChargeAlarmOn(next);
    if (!context.mounted) return;
    if (ok && next) {
      final battery = context.read<Ring>().battery;
      if (battery != null) {
        await BatteryNotificationService.onBatteryLevel(battery);
      }
    }
    if (!context.mounted) return;
    if (!ok && next) {
      picMessage(context, '알림 권한이 필요합니다. 설정에서 알림을 허용해 주세요.');
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      PicRow(
        '건강 모니터링 설정',
        inset: 0,
        icon: sh.LucideIcons.heartPulse,
        onPressed: () => Navigator.pushNamed(context, '/monitoring-setting'),
      ),
      const sh.Divider(),
      PicToggleRow(
        '배터리·충전 알림',
        inset: 0,
        icon: sh.LucideIcons.batteryCharging,
        value: context.watch<UserSetting>().isChargeAlarmOn,
        onChanged: (_) => _toggleChargeAlarm(context),
      ),
      const sh.Divider(),
      PicRow(
        '펌웨어 업데이트',
        inset: 0,
        icon: sh.LucideIcons.download,
        onPressed: () =>
            Navigator.pushNamed(context, FirmwareUpdateScreen.routeName),
      ),
      const sh.Divider(),
      PicRow(
        '시스템 설정',
        inset: 0,
        icon: sh.LucideIcons.settings,
        onPressed: () => Navigator.pushNamed(context, '/system-setting'),
      ),
    ],
  );
}
