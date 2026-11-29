import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import '../../../l10n/picnique_locale.dart';
import '../../../providers/user_setting.dart';
import '../../picnique_ui.dart';

Future<void> showActivityGoalEditor(
  BuildContext context,
  UserSetting settings,
) {
  final locale = Localizations.localeOf(context).toLanguageTag();
  return showGeneralDialog<void>(
    context: context,
    barrierLabel: picniqueTr(context, '닫기'),
    transitionDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 140),
    pageBuilder: (_, _, _) =>
        _ActivityGoalEditor(settings: settings, locale: locale),
  );
}

class _ActivityGoalEditor extends StatefulWidget {
  const _ActivityGoalEditor({required this.settings, required this.locale});

  final UserSetting settings;
  final String locale;

  @override
  State<_ActivityGoalEditor> createState() => _ActivityGoalEditorState();
}

class _ActivityGoalEditorState extends State<_ActivityGoalEditor> {
  late final _kcal = TextEditingController(
    text: widget.settings.activityGoals.caloriesKcal.toString(),
  );
  late final _steps = TextEditingController(
    text: widget.settings.activityGoals.steps.toString(),
  );
  late final _distanceFormat = NumberFormat('0.##', widget.locale);
  late final _distance = TextEditingController(
    text: _distanceFormat.format(widget.settings.activityGoals.distanceKm),
  );

  bool _saving = false;
  bool _saveFailed = false;
  bool _invalidKcal = false;
  bool _invalidSteps = false;
  bool _invalidDistance = false;

  @override
  void dispose() {
    _kcal.dispose();
    _steps.dispose();
    _distance.dispose();
    super.dispose();
  }

  int? _whole(String input, int max) {
    if (!RegExp(r'^[0-9]+$').hasMatch(input)) return null;
    final value = int.tryParse(input);
    return value != null && value >= 1 && value <= max ? value : null;
  }

  int? _meters(String input) {
    // Some numeric keyboards supply a dot even in comma-decimal locales.
    // Limit the fractional part to two digits to avoid interpreting a pasted
    // thousands group as a decimal value.
    final separator = _distanceFormat.symbols.DECIMAL_SEP;
    final normalized = input.replaceAll(separator, '.');
    if (!RegExp(
      r'^(?:[0-9]+(?:\.[0-9]{1,2})?|\.[0-9]{1,2})$',
    ).hasMatch(normalized)) {
      return null;
    }
    final km = double.tryParse(normalized);
    if (km == null ||
        !km.isFinite ||
        km < DailyActivityGoals.minDistanceMeters / 1000 ||
        km > DailyActivityGoals.maxDistanceMeters / 1000) {
      return null;
    }
    return (km * 1000).round();
  }

  Future<void> _save() async {
    if (_saving) return;
    final kcal = _whole(_kcal.text.trim(), DailyActivityGoals.maxCaloriesKcal);
    final steps = _whole(_steps.text.trim(), DailyActivityGoals.maxSteps);
    final meters = _meters(_distance.text.trim());
    setState(() {
      _invalidKcal = kcal == null;
      _invalidSteps = steps == null;
      _invalidDistance = meters == null;
      _saveFailed = false;
      _saving = kcal != null && steps != null && meters != null;
    });
    if (kcal == null || steps == null || meters == null) return;

    try {
      final saved = await widget.settings.setActivityGoals(
        DailyActivityGoals(
          caloriesKcal: kcal,
          steps: steps,
          distanceMeters: meters,
        ),
      );
      if (!mounted) return;
      if (saved) {
        Navigator.of(context).pop();
        return;
      }
    } catch (_) {
      if (!mounted) return;
    }
    setState(() {
      _saving = false;
      _saveFailed = true;
    });
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required String? error,
    bool isDistance = false,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ExcludeSemantics(child: Text(label, style: bodyStyle)),
      const SizedBox(height: 6),
      Semantics(
        label: label,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: sh.TextField(
            controller: controller,
            enabled: !_saving,
            style: bodyStyle,
            keyboardType: TextInputType.numberWithOptions(decimal: isDistance),
            textInputAction: isDistance
                ? TextInputAction.done
                : TextInputAction.next,
            onSubmitted: isDistance ? (_) => _save() : null,
          ),
        ),
      ),
      if (error != null) ...[
        const SizedBox(height: 6),
        Semantics(liveRegion: true, child: Text(error, style: detailStyle)),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    final grouped = NumberFormat.decimalPattern(widget.locale);
    String range(String key, String min, String max) => picniqueTr(
      context,
      key,
    ).replaceAll('{min}', min).replaceAll('{max}', max);
    String wholeRange(int max) => range(
      '정수를 입력해 주세요 ({min}~{max}).',
      grouped.format(1),
      grouped.format(max),
    );

    return PopScope(
      canPop: !_saving,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: PicPanel(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: const LocalText('일일 활동 목표', style: titleStyle),
                      ),
                      const SizedBox(height: 16),
                      _field(
                        label: '${picniqueTr(context, '칼로리')} (kcal)',
                        controller: _kcal,
                        error: _invalidKcal
                            ? wholeRange(DailyActivityGoals.maxCaloriesKcal)
                            : null,
                      ),
                      const SizedBox(height: 12),
                      _field(
                        label: picniqueTr(context, '걸음수'),
                        controller: _steps,
                        error: _invalidSteps
                            ? wholeRange(DailyActivityGoals.maxSteps)
                            : null,
                      ),
                      const SizedBox(height: 12),
                      _field(
                        label: '${picniqueTr(context, '거리')} (km)',
                        controller: _distance,
                        isDistance: true,
                        error: _invalidDistance
                            ? range(
                                '{min}~{max} km를 소수 둘째 자리까지 입력해 주세요.',
                                _distanceFormat.format(
                                  DailyActivityGoals.minDistanceMeters / 1000,
                                ),
                                _distanceFormat.format(
                                  DailyActivityGoals.maxDistanceMeters / 1000,
                                ),
                              )
                            : null,
                      ),
                      if (_saveFailed) ...[
                        const SizedBox(height: 12),
                        Semantics(
                          liveRegion: true,
                          child: const LocalText(
                            '목표를 저장하지 못했어요.',
                            style: detailStyle,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      PicAction(
                        '저장',
                        primary: true,
                        onPressed: _saving ? null : _save,
                      ),
                      PicAction(
                        '취소',
                        quiet: true,
                        onPressed: _saving
                            ? null
                            : () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
