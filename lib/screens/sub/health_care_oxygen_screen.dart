import 'package:intl/intl.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' show Colors;
import '../../integrations/rwfit/ring_backend.dart';
import 'dart:async';
import '../../widgets/healthcare/metric_insight.dart';

import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:flutter/services.dart';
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
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';

double calculateIntervalY(double localMaxY, double localMinY) {
  final double diff = localMaxY - localMinY;
  if (diff < 4) return 1;
  if (diff < 8) return 2;
  return 5;
}

class HealthCareOxygenScreen extends StatefulWidget {
  const HealthCareOxygenScreen({super.key});

  @override
  State<HealthCareOxygenScreen> createState() => _HealthCareOxygenScreenState();
}

class _HealthCareOxygenScreenState extends State<HealthCareOxygenScreen> {
  final String unit = "%";
  ToggleRange _selectedRange = ToggleRange.day;

  String _latestLabel = "-";
  String _latestValueText = "-";
  bool _latestLoading = false;
  DateTime? _sampleDate;
  int _latestRequest = 0;

  final platform = const MethodChannel('com.example.picnique_ring/ble');
  HealthDataRefreshNotifier? _healthRefresh;

  @override
  void initState() {
    super.initState();
    _loadLatestOxygen();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextRefresh = context.read<HealthDataRefreshNotifier>();
    if (!identical(_healthRefresh, nextRefresh)) {
      _healthRefresh?.removeListener(_onHealthDataRefresh);
      _healthRefresh = nextRefresh;
      _healthRefresh!.addListener(_onHealthDataRefresh);
    }
  }

  @override
  void dispose() {
    _healthRefresh?.removeListener(_onHealthDataRefresh);
    super.dispose();
  }

  void _onHealthDataRefresh() {
    if (_healthRefresh?.affects(DataType.Oxygen) ?? false) {
      unawaited(_reloadLatestFromDb());
    }
  }

  Future<void> _reloadLatestFromDb() async {
    final request = ++_latestRequest;
    try {
      final db = DbManager.I.heartDB;
      final q = db.select(db.bloodOxygenDetails)
        ..where((t) => t.spo2.isBetweenValues(1, 100))
        ..orderBy([
          (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
        ])
        ..limit(1);

      final rows = await q.get();
      if (!mounted || request != _latestRequest) return;
      if (rows.isEmpty) {
        setState(() {
          _latestLoading = false;
          _latestLabel = '데이터 없음';
          _sampleDate = null;
          _latestValueText = '-';
        });
        return;
      }
      final r = rows.first;
      setState(() {
        _latestLoading = false;
        _latestValueText = r.spo2.toString();
        _sampleDate = r.date.toLocal();
      });
    } catch (_) {
      // Preserve the last successfully loaded measurement.
    } finally {
      if (mounted && request == _latestRequest && _latestLoading) {
        setState(() => _latestLoading = false);
      }
    }
  }

  Future<void> _loadLatestOxygen() async {
    final request = ++_latestRequest;
    setState(() => _latestLoading = true);
    try {
      // 1) 최근 3일 산소 데이터 동기화
      // 프로젝트에 없다면 주석 처리
      await RingBackend.refresh(() => syncRecent3DaysOxygenToDb(platform));

      final db = DbManager.I.heartDB;

      // 2) spo2 > 0 최신 1건
      final q = db.select(db.bloodOxygenDetails)
        ..where((t) => t.spo2.isBetweenValues(1, 100))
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
        _latestValueText = r.spo2.toString();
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
      header: PicHeading("혈중산소포화도"),
      body: SingleChildScrollView(
        child: Padding(
          padding: pageInsets,
          child: Column(
            children: [
              RealTimeDataCard(
                dataType: DataType.Oxygen,
                iconSvgPath: "assets/icons/oxygen.svg",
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
                dataType: DataType.Oxygen,
                insightBuilder: (history) =>
                    MetricInsight(history: history, metric: DataType.Oxygen),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
