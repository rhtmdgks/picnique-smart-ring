import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import '../../integrations/rwfit/ring_backend.dart';
import '../../l10n/picnique_locale.dart';
import '../../providers/ring.dart';
import '../../providers/user_setting.dart';
import '../../services/battery_notification_service.dart';
import '../../services/ring_battery_alert_copy.dart';
import '../picnique_ui.dart';

class RingBatteryAlertRow extends StatefulWidget {
  const RingBatteryAlertRow({super.key});
  @override
  State<RingBatteryAlertRow> createState() => _RingBatteryAlertRowState();
}

class _RingBatteryAlertRowState extends State<RingBatteryAlertRow>
    with WidgetsBindingObserver {
  bool _busy = false;
  bool _osBlocked = false;
  int _checks = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final check = ++_checks;
    try {
      final blocked =
          await BatteryNotificationService.isEnabled() &&
          !await BatteryNotificationService.hasNotificationPermission(
            lowChannel: true,
          );
      if (mounted && check == _checks && _osBlocked != blocked) {
        setState(() => _osBlocked = blocked);
      }
    } catch (_) {
      /* Keep the switch usable when the OS is unavailable. */
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _toggle(bool enable) async {
    if (_busy) return;
    ++_checks;
    setState(() => _busy = true);
    try {
      final ok = await context.read<UserSetting>().setIsChargeAlarmOn(enable);
      if (!mounted) return;
      if (!ok) {
        picMessage(context, '알림 권한이 필요합니다. 설정에서 알림을 허용해 주세요.');
      } else if (enable) {
        final session = RingBackend.rwfit;
        final link = session?.device;
        if (session != null && link != null && session.ready) {
          await BatteryNotificationService.onBatteryLevel(
            session.battery,
            ring: session.identity(link),
            stillConnected: () =>
                session.ready && identical(session.device, link),
          );
        } else if (session == null) {
          final legacy = context.read<Ring>();
          if (legacy.isConnected &&
              legacy.hasFreshBatteryFromDevice &&
              !legacy.isCharging) {
            await BatteryNotificationService.onBatteryLevel(
              legacy.battery,
              stillConnected: () => legacy.isConnected,
            );
          }
        }
      }
    } catch (_) {
      if (mounted) picMessage(context, '알림 권한이 필요합니다. 설정에서 알림을 허용해 주세요.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<UserSetting>();
    final copy = ringBatteryAlertCopy(PicniqueStrings.of(context).code);
    return PicToggleRow(
      RingBackend.isRwfit ? copy.title : '배터리·충전 알림',
      subtitle: _osBlocked ? '알림 권한이 필요합니다. 설정에서 알림을 허용해 주세요.' : copy.hint,
      inset: 12,
      icon: sh.LucideIcons.batteryCharging,
      value: settings.isChargeAlarmOn,
      onChanged: _busy || !settings.isLoaded ? null : _toggle,
    );
  }
}
