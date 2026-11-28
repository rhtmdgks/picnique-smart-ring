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
    try {
      final db = DbManager.I.heartDB;
      final q = db.select(db.bloodOxygenDetails)
        ..where((t) => t.spo2.isBetweenValues(1, 100))
        ..orderBy([
          (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
        ])
        ..limit(1);

      final rows = await q.get();
      if (!mounted) return;
      if (rows.isEmpty) {
        setState(() {
          _latestLabel = '데이터 없음';
          _latestValueText = '-';
        });
        return;
      }
      final r = rows.first;
      setState(() {
        _latestValueText = r.spo2.toString();
        _latestLabel = _formatAgo(DateTime.now().difference(r.date));
      });
    } catch (_) {}
  }

  String _formatAgo(Duration d) {
    if (d.inSeconds < 60) return "방금 전";
    final m = d.inMinutes;
    if (m < 200) return "${d.inHours * 60 + m}분 전";
    final h = d.inHours;
    if (h < 24) {
      return "$h시간 전";
    }
    final days = d.inDays;
    return "$days일 전";
  }

  Future<void> _loadLatestOxygen() async {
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
      if (rows.isEmpty) {
        _latestLabel = "데이터 없음";
        _latestValueText = "-";
      } else {
        final r = rows.first;
        _latestValueText = r.spo2.toString();
        final diff = DateTime.now().difference(r.date);
        _latestLabel = _formatAgo(diff);
      }
    } catch (e) {
      _latestLabel = "불러오기 오류";
      _latestValueText = "-";
    } finally {
      if (mounted) setState(() => _latestLoading = false);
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
                realTime: _latestLoading ? "대기 중" : _latestLabel,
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
