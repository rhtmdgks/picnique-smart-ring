import 'package:intl/intl.dart';
import '../../integrations/rwfit/ring_backend.dart';
import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:picnique_rosary_healthcare_smartring/core/enum/bar.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';
import '../../widgets/picnique_ui.dart';
import 'package:picnique_rosary_healthcare_smartring/util/BLEUtil.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/metric_insight.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/vital_range_summary.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/real_time_card.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/health_chart_card.dart';
import 'package:provider/provider.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/ring.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ble_command_queue.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_data_refresh_notifier.dart';

// 추가: DB와 정렬용 drift

double calculateIntervalY(double localMaxY, double localMinY) {
  final double difference = localMaxY - localMinY;

  if (difference < 40) {
    return 5;
  } else if (difference < 80) {
    return 10;
  } else {
    return 20;
  }
}

class HealthCareHeartScreen extends StatefulWidget {
  const HealthCareHeartScreen({super.key});

  @override
  State<HealthCareHeartScreen> createState() => _HealthCareHeartScreenState();
}

class _HealthCareHeartScreenState extends State<HealthCareHeartScreen> {
  final String unit = "bpm";
  ToggleRange _selectedRange = ToggleRange.day;

  // 최신 데이터 표시용 상태
  String _latestLabel = '';
  DateTime? _sampleDate;
  String _latestBpmText = '';
  bool _latestLoading = false;
  bool _hrSyncStarted = false;
  Ring? _ring;
  HealthDataRefreshNotifier? _healthRefresh;

  @override
  void initState() {
    super.initState();
    _loadLatestHeart(syncFromRing: false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextRing = context.read<Ring>();
    if (!identical(_ring, nextRing)) {
      _ring?.removeListener(_onRingStateChanged);
      _ring = nextRing;
      _ring!.addListener(_onRingStateChanged);
      _onRingStateChanged();
    }
    final nextRefresh = context.read<HealthDataRefreshNotifier>();
    if (!identical(_healthRefresh, nextRefresh)) {
      _healthRefresh?.removeListener(_onHealthDataRefresh);
      _healthRefresh = nextRefresh;
      _healthRefresh!.addListener(_onHealthDataRefresh);
    }
  }

  @override
  void dispose() {
    _ring?.removeListener(_onRingStateChanged);
    _healthRefresh?.removeListener(_onHealthDataRefresh);
    super.dispose();
  }

  void _onHealthDataRefresh() {
    if (_healthRefresh?.affects(DataType.HeartRate) ?? false) {
      unawaited(_loadLatestHeart(syncFromRing: false));
    }
  }

  void _onRingStateChanged() {
    if (_ring?.sdkReady == true && !_hrSyncStarted) {
      _hrSyncStarted = true;
      unawaited(_loadLatestHeart(syncFromRing: true));
    }
  }

  Future<void> _loadLatestHeart({required bool syncFromRing}) async {
    if (syncFromRing && _ring?.sdkReady != true) return;

    setState(() => _latestLoading = true);
    try {
      // Dart BLE 직렬 큐 — iOS/Android 모두 0x15 → DB 동기화 가능.
      if (syncFromRing) {
        await RingBackend.refresh(() async {
          await syncRecent3DaysHeartToDb(BleCommandQueue.channel);
        });
      }
      final sample = (await BleRepository.recentHeartSamples(
        limit: 1,
      )).firstOrNull;
      _sampleDate = sample?.date;
      _latestLabel = sample == null ? '측정 데이터 없음' : '';
      _latestBpmText = sample?.bpm.toString() ?? '';
    } catch (_) {
      _sampleDate = null;
      _latestLabel = "불러오기 오류";
      _latestBpmText = '';
    } finally {
      if (mounted) setState(() => _latestLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PicPage(
      header: PicHeading("심박수"),
      body: SingleChildScrollView(
        child: Padding(
          padding: pageInsets,
          child: Column(
            children: [
              RealTimeDataCard(
                dataType: DataType.HeartRate,
                iconSvgPath: "assets/icons/heart.svg",
                realTime: _latestLoading
                    ? "대기 중"
                    : _sampleDate == null
                    ? _latestLabel
                    : DateFormat.yMMMd(
                        Localizations.localeOf(context).toLanguageTag(),
                      ).add_jm().format(_sampleDate!),
                realTimeData: _latestBpmText.isEmpty
                    ? const SizedBox.shrink()
                    : Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: _latestBpmText,
                              style: titleStyle.copyWith(
                                color: inkColor,
                                fontSize:
                                    MediaQuery.textScalerOf(
                                          context,
                                        ).scale(16) >=
                                        24
                                    ? 36
                                    : 43,
                                height: 1.12,
                                letterSpacing: -1.4,
                              ),
                            ),
                            TextSpan(
                              text: '  $unit',
                              style: detailStyle.copyWith(
                                color: secondaryInk,
                                fontSize: 17,
                              ),
                            ),
                          ],
                        ),
                      ),
                isButtonExist: true,
              ),
              const SizedBox(height: 24),
              HealthChartCard(
                unit: unit,
                selectedRange: _selectedRange,
                onChanged: (range) {
                  setState(() {
                    _selectedRange = range;
                  });
                },
                barType: GraphType.dot,
                intervalYFunc: calculateIntervalY,
                dataType: DataType.HeartRate,
                insightBuilder: (history) =>
                    MetricInsight(history: history, metric: DataType.HeartRate),
                summaryBuilder: (history) => VitalRangeSummary(
                  history: history,
                  metric: DataType.HeartRate,
                  unit: unit,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
