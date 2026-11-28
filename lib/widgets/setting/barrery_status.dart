import 'package:flutter/widgets.dart';
import '../picnique_ui.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/colors.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/fonts.dart';

class BatteryStatus extends StatelessWidget {
  const BatteryStatus({
    super.key,
    required this.battery,
    this.isCharging = false,
    this.isLoading = false,
    this.darkInk = false,
  });

  final int? battery;
  final bool darkInk;
  final bool isCharging;
  final bool isLoading;

  String get _iconName {
    if (isCharging) return 'charge';
    final level = battery ?? 0;
    if (level < 20) return 'battery_20';
    if (level < 40) return 'battery_40';
    if (level < 60) return 'battery_60';
    if (level < 80) return 'battery_80';
    return 'battery_100';
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading && battery == null) {
      return LocalText(
        '배터리 조회 중…',
        style: TextStyle(
          color: darkInk ? mutedPlum : AppColors.lightGray,
          fontSize: 17,
          fontWeight: AppFontWeight.light,
        ),
      );
    }

    if (battery == null) {
      return LocalText(
        '배터리 —',
        style: TextStyle(
          color: darkInk ? mutedPlum : AppColors.lightGray,
          fontSize: 17,
          fontWeight: AppFontWeight.light,
        ),
      );
    }

    final label = isCharging ? '충전 중 $battery%' : '$battery%';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SvgPicture.asset(
          'assets/icons/$_iconName.svg',
          width: opticalSize(context, 19),
          height: opticalSize(context, 19),
          colorFilter: ColorFilter.mode(
            darkInk
                ? plumInk
                : (isCharging ? AppColors.lightPurple : AppColors.lightGray),
            BlendMode.srcIn,
          ),
        ),
        const SizedBox(width: 4),
        LocalText(
          label,
          style: TextStyle(
            color: darkInk
                ? plumInk
                : (isCharging ? AppColors.lightPurple : AppColors.lightGray),
            fontSize: 17,
            fontWeight: AppFontWeight.medium,
          ),
        ),
      ],
    );
  }
}
