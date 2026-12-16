import 'dart:async';

import '../widgets/picnique_ui.dart';
import '../integrations/rwfit/ring_backend.dart';
import '../integrations/rwfit/rwfit_session.dart';
import 'package:rwfit_ble/rwfit_ble.dart';
import 'package:flutter/material.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:flutter_svg/svg.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/colors.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/monitoring_setting.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/layouts/background_layout.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/setting/setting_toggle_row.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/sub_app_bar.dart';
import 'package:provider/provider.dart';

class MonitoringSettingScreen extends StatefulWidget {
  const MonitoringSettingScreen({super.key});

  @override
  State<MonitoringSettingScreen> createState() =>
      _MonitoringSettingScreenState();
}

class _MonitoringSettingScreenState extends State<MonitoringSettingScreen> {
  Map<String, TimedConfig> _rwSettings = {};
  bool _rwBusy = false;
  String? _rwError;
  Timer? _retry;
  int _retryStep = 0;

  void _scheduleRetry() {
    if (!mounted || RingBackend.rwfit?.userDisconnected == true) return;
    const delays = [2, 5, 10, 20, 30];
    _retry?.cancel();
    final seconds = delays[_retryStep];
    if (_retryStep < delays.length - 1) _retryStep++;
    _retry = Timer(Duration(seconds: seconds), () {
      if (!mounted || RingBackend.rwfit?.userDisconnected == true) return;
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed ||
          WidgetsBinding.instance.lifecycleState == null) {
        unawaited(_loadRwfit());
      } else {
        _scheduleRetry();
      }
    });
  }

  @override
  void dispose() {
    _retry?.cancel();
    super.dispose();
  }
  @override
  void initState() {
    super.initState();
    if (RingBackend.isRwfit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadRwfit();
      });
    }
  }

  Future<void> _loadRwfit() async {
    if (_rwBusy || !mounted) return;
    _retry?.cancel();
    setState(() { _rwBusy = true; _rwError = null; });
    try {
      final values = await RingBackend.rwfit!.readMonitoring();
      if (mounted) {
        setState(() {
          _rwSettings = values;
          _rwError = values.length == 3 ? null : '장치 설정 확인 중 · 자동으로 다시 시도합니다';
        });
        if (values.length == 3) { _retryStep = 0; } else { _scheduleRetry(); }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _rwSettings = {};
          _rwError = '장치 설정 확인 중 · 자동으로 다시 시도합니다';
        });
        _scheduleRetry();
      }
    } finally {
      if (mounted) setState(() => _rwBusy = false);
    }
  }

  Future<void> _setRwfit(String kind, bool enabled) async {
    if (_rwBusy) return;
    setState(() {
      _rwBusy = true;
      _rwError = null;
    });
    try {
      final actual = await RingBackend.rwfit!.setMonitoring(kind, enabled);
      if (mounted) setState(() => _rwSettings[kind] = actual);
    } catch (e) {
      if (mounted)
        setState(() {
          _rwSettings.remove(kind);
          _rwError = e.toString();
          _scheduleRetry();
        });
    } finally {
      if (mounted) setState(() => _rwBusy = false);
    }
  }

  Future<void> _setHeartRateInterval(int minutes) async {
    if (_rwBusy) return;
    setState(() {
      _rwBusy = true;
      _rwError = null;
    });
    try {
      final actual = await RingBackend.rwfit!.setHeartRateMonitoringInterval(
        minutes,
      );
      if (mounted) setState(() => _rwSettings['hr'] = actual);
    } catch (e) {
      if (mounted)
        setState(() {
          _rwSettings.remove('hr');
          _rwError = e.toString();
          _scheduleRetry();
        });
    } finally {
      if (mounted) setState(() => _rwBusy = false);
    }
  }

  Widget _rwfitSettings() {
    final heartRate = _rwSettings['hr'];
    return PicPage(
      header: const PicHeading('건강 모니터링 설정'),
      body: ListView(
        padding: pageInsets,
        children: [
          if (_rwBusy)
            Semantics(
              liveRegion: true,
              child: const LocalText('대기 중', style: detailStyle),
            ),
          if (_rwError != null)
            Semantics(
              liveRegion: true,
              child: LocalText(_rwError!, style: bodyStyle),
            ),
          if (_rwError != null)
            PicAction('장치 설정 다시 읽기', onPressed: _rwBusy ? null : _loadRwfit),
          PicPanel(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                for (final item in const {
                  'hr': '심박수',
                  'bo': '혈중산소',
                  'pressure': '스트레스',
                }.entries)
                  if (_rwSettings[item.key] case final config?)
                    PicToggleRow(
                      item.value,
                      value: config.isOpen,
                      subtitle: '자동 측정 간격: ${config.duration}분',
                      onChanged: _rwBusy ? null : (v) => _setRwfit(item.key, v),
                    )
                  else
                    PicRow(
                      item.value,
                      key: ValueKey('rwfit-monitoring-unknown-${item.key}'),
                      subtitle: '장치 상태 확인 전',
                      onPressed: null,
                    ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          PicPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const LocalText('심박수 자동 측정 간격', style: titleStyle),
                const LocalText('기본값 60분', style: detailStyle),
                const SizedBox(height: 10),
                Row(
                  key: const ValueKey('rwfit-interval-controls'),
                  children: [
                    for (final (index, minutes)
                        in RwfitSession.heartRateIntervals.indexed) ...[
                      if (index > 0) const SizedBox(width: 10),
                      Expanded(
                        child: Semantics(
                          selected: heartRate?.duration == minutes,
                          child: PicAction(
                            '$minutes분',
                            key: ValueKey('rwfit-interval-$minutes'),
                            centerContent: true,
                            primary: heartRate?.duration == minutes,
                            onPressed: _rwBusy || heartRate == null
                                ? null
                                : () {
                                    if (heartRate.duration != minutes) {
                                      _setHeartRateInterval(minutes);
                                    }
                                  },
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (RingBackend.isRwfit) return _rwfitSettings();
    return Consumer<MonitoringSetting>(
      builder: (context, monitoringSettingProvider, child) {
        final List<Map<String, dynamic>> monitoringSettingRows = [
          {
            "title": "걸음수",
            "iconSvgPath": "assets/icons/step.svg",
            "isToggleOn": monitoringSettingProvider.isStepOn,
            "onTap": () {
              monitoringSettingProvider.setIsStepOn(
                !monitoringSettingProvider.isStepOn,
              );
            },
          },
          {
            "title": "수면",
            "iconSvgPath": "assets/icons/sleep.svg",
            "isToggleOn": monitoringSettingProvider.isSleepOn,
            "onTap": () {
              monitoringSettingProvider.setIsSleepOn(
                !monitoringSettingProvider.isSleepOn,
              );
            },
          },
          {
            "title": "심박수",
            "iconSvgPath": "assets/icons/heart.svg",
            "isToggleOn": monitoringSettingProvider.isHeartRateOn,
            "onTap": () {
              monitoringSettingProvider.setIsHeartRateOn(
                !monitoringSettingProvider.isHeartRateOn,
              );
            },
          },
          {
            "title": "혈중 산소 포화도",
            "iconSvgPath": "assets/icons/oxygen.svg",
            "isToggleOn": monitoringSettingProvider.isBloodOxygenOn,
            "onTap": () {
              monitoringSettingProvider.setIsBloodOxygenOn(
                !monitoringSettingProvider.isBloodOxygenOn,
              );
            },
          },
          {
            "title": "스트레스",
            "iconSvgPath": "assets/icons/stress.svg",
            "isToggleOn": monitoringSettingProvider.isStressOn,
            "onTap": () {
              monitoringSettingProvider.setIsStressOn(
                !monitoringSettingProvider.isStressOn,
              );
            },
          },
          {
            "title": "활동",
            "iconSvgPath": "assets/icons/activity.svg",
            "isToggleOn": monitoringSettingProvider.isActivityOn,
            "onTap": () {
              monitoringSettingProvider.setIsActivityOn(
                !monitoringSettingProvider.isActivityOn,
              );
            },
          },
        ];

        return BackgroundLayout(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: SubAppBar(title: "건강 모니터링 설정"),
            body: Padding(
              padding: EdgeInsetsGeometry.all(12),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 20),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var monitoringSettingRow
                        in monitoringSettingRows.asMap().entries)
                      SettingToggleRow(
                        left: SvgPicture.asset(
                          monitoringSettingRow.value["iconSvgPath"]!,
                          colorFilter: ColorFilter.mode(
                            AppColors.lightPurple,
                            BlendMode.srcIn,
                          ),
                          width: 40,
                          height: 40,
                          fit: BoxFit.scaleDown,
                        ),
                        title: monitoringSettingRow.value["title"]!,
                        isLast:
                            monitoringSettingRow.key ==
                            monitoringSettingRows.length - 1,
                        isToggleOn: monitoringSettingRow.value["isToggleOn"]!,
                        onTap: monitoringSettingRow.value["onTap"]!,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
