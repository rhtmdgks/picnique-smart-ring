import 'package:intl/intl.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' show Colors;
import '../../integrations/rwfit/ring_backend.dart';
import 'dart:async';
import '../../widgets/healthcare/metric_insight.dart';

import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:picnique_rosary_healthcare_smartring/core/constants/colors.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/fonts.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/bar.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';
import '../../widgets/picnique_ui.dart';
import 'package:picnique_rosary_healthcare_smartring/util/BLEUtil.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/real_time_card.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/health_chart_card.dart';
import 'package:provider/provider.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_data_refresh_notifier.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/ring.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ble_command_queue.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';

// y축 간격은 간단 고정
double calculateIntervalY(double localMaxY, double localMinY) => 20;

class HealthCareStressScreen extends StatefulWidget {
  const HealthCareStressScreen({super.key});

  @override
  State<HealthCareStressScreen> createState() => _HealthCareStressScreenState();
}

class _HealthCareStressScreenState extends State<HealthCareStressScreen> {
  ToggleRange _selectedRange = ToggleRange.day;

  // 최신 데이터 표시용
  String _latestLabel = "-"; // "5분 전" 등
  String _latestValueText = "-"; // "30" 등
  bool _latestLoading = false;
  DateTime? _sampleDate;
  int _latestRequest = 0;
  static const unit = '점';

  final platform = BleCommandQueue.channel;
  HealthDataRefreshNotifier? _healthRefresh;
  Ring? _ring;
  bool _stressSyncStarted = false;

  @override
  void initState() {
    super.initState();
    _loadLatestStress(skipSync: true);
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

  void _onRingStateChanged() {
    if (_ring?.sdkReady == true && !_stressSyncStarted) {
      _stressSyncStarted = true;
      unawaited(_loadLatestStress());
    }
  }

  void _onHealthDataRefresh() {
    if (_healthRefresh?.affects(DataType.Stress) ?? false) {
      unawaited(_loadLatestStress(skipSync: true));
    }
  }

  Future<void> _loadLatestStress({bool skipSync = false}) async {
    final request = ++_latestRequest;
    setState(() => _latestLoading = true);
    try {
      // Dart BLE 직렬 큐 — iOS/Android 모두 0x37 → DB 동기화.
      if (!skipSync) {
        await RingBackend.refresh(() async {
          await syncRecent7DaysStressToDb(platform);
        });
      }

      final db = DbManager.I.heartDB;

      // 2) stress > 0 최신 1건
      final q = db.select(db.stressDetails)
        ..where((t) => t.stress.isBetweenValues(1, 100))
        ..orderBy([
          (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
        ])
        ..limit(1);

      final rows = await q.get();
      if (!mounted || request != _latestRequest) return;
      if (rows.isEmpty) {
        _latestLabel = "데이터 없음";
        _sampleDate = null;
        _latestValueText = "-";
      } else {
        final r = rows.first;
        _latestValueText = r.stress.toString();

        _sampleDate = r.date.toLocal();
      }
    } catch (_) {
      if (!mounted || request != _latestRequest) return;
      _latestLabel = "불러오기 오류";
      _sampleDate = null;
      _latestValueText = "-";
    } finally {
      if (mounted && request == _latestRequest)
        setState(() => _latestLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PicPage(
      header: PicHeading("스트레스"),
      body: SingleChildScrollView(
        child: Padding(
          padding: pageInsets,
          child: Column(
            children: [
              RealTimeDataCard(
                dataType: DataType.Stress,
                iconSvgPath: "assets/icons/stress.svg",
                realTime: _latestLoading
                    ? "대기 중"
                    : _sampleDate == null
                    ? _latestLabel
                    : DateFormat.yMMMd(
                        Localizations.localeOf(context).toLanguageTag(),
                      ).add_jm().format(_sampleDate!),
                realTimeData: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    LocalText(
                      _latestValueText,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 38,
                        fontWeight: AppFontWeight.semiBold,
                      ),
                    ),
                    SizedBox(width: 4),
                    LocalText(
                      unit,
                      style: TextStyle(
                        color: AppColors.lightGray,
                        fontSize: 16,
                        fontWeight: AppFontWeight.regular,
                      ),
                    ),
                  ],
                ),
                isButtonExist: true,
              ),
              const SizedBox(height: 24),
              HealthChartCard(
                unit: unit,
                selectedRange: _selectedRange,
                onChanged: (range) => setState(() => _selectedRange = range),
                barType: GraphType.dot,
                intervalYFunc: calculateIntervalY,
                dataType: DataType.Stress,
                insightBuilder: (history) =>
                    MetricInsight(history: history, metric: DataType.Stress),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
