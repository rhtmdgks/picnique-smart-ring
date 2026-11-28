import 'package:flutter/material.dart';
import '../../l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/fonts.dart';

class SettingRowAtomic extends StatelessWidget {
  const SettingRowAtomic({
    super.key,
    required this.title,
    required this.isLast,
    required this.left,
    required this.right,
  });

  final String title;
  final bool isLast;
  final Widget left, right;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isLast
                  ? Colors.transparent
                  : Colors.white.withValues(alpha: 0.1),
              width: 1,
            ),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  left,
                  const SizedBox(width: 12),
                  Flexible(
                    child: LocalText(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: AppFontWeight.semiBold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            right,
          ],
        ),
      ),
    );
  }
}
