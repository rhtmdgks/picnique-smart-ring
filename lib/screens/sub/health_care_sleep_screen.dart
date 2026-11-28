import '../../integrations/rwfit/ring_backend.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:provider/provider.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_data_refresh_notifier.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_sleep_sync_service.dart';
import 'package:picnique_rosary_healthcare_smartring/services/sleep_session_repository.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/colors.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/fonts.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/bar.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/sleep.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/layouts/background_layout.dart';
import 'package:picnique_rosary_healthcare_smartring/util/TrendUtil.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/health_message.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/real_time_card.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/health_chart_card.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/sub_app_bar.dart';

// y축 간격은 간단 고정
double calculateIntervalY(double localMaxY, double localMinY) {
  final diff =
      (localMaxY - localMinY) / Duration.millisecondsPerHour.toDouble();
  final hour = Duration.millisecondsPerHour.toDouble();
  if (diff.abs() <= 4) {
    return hour;
  } else if (diff.abs() <= 8) {
    return hour * 2;
  } else if (diff.abs() <= 16) {
    return hour * 4;
  }
  {
    return hour * 6;
  }
}

class HealthCareSleepScreen extends StatefulWidget {
  const HealthCareSleepScreen({super.key});

  @override
  State<HealthCareSleepScreen> createState() => _HealthCareSleepScreenState();
}

class _HealthCareSleepScreenState extends State<HealthCareSleepScreen> {
  ToggleRange _selectedRange = ToggleRange.day;

  bool _loading = false;
  String? _error;

  NightSleepSummary? _night;

  Future<String>? _sleepMessageFuture;
  HealthDataRefreshNotifier? _healthRefresh;

  @override
  void initState() {
    super.initState();
    // Sync first, then read DB — otherwise UI shows empty stale sleep.
    unawaited(_syncThenLoad());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = context.read<HealthDataRefreshNotifier>();
    if (identical(_healthRefresh, next)) return;
    _healthRefresh?.removeListener(_onHealthDataRefresh);
    _healthRefresh = next;
    _healthRefresh!.addListener(_onHealthDataRefresh);
  }

  @override
  void dispose() {
    _healthRefresh?.removeListener(_onHealthDataRefresh);
    super.dispose();
  }

  void _onHealthDataRefresh() {
    if (!(_healthRefresh?.affects(DataType.Sleep) ?? false)) return;
    // Defer — notifyListeners may fire during build (sync from initState).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_loadSessions());
      setState(() {
        _sleepMessageFuture = _loadSleepMessages();
      });
    });
  }

  Future<void> _syncThenLoad() async {
    setState(() => _loading = true);
    try {
      await RingBackend.refresh(() async {
        await RingSleepSyncService.instance.syncDetailIfIdle();
      });
    } catch (e) {
      debugPrint('[SLEEP_UI] sync failed: $e');
    }
    if (!mounted) return;
    _sleepMessageFuture = _loadSleepMessages();
    await _loadSessions();
  }

  Future<void> _loadSessions() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = SleepSessionRepository.instance;
      final night = await repo.latestNight();
      if (!mounted) return;
      setState(() {
        _night = night;
        _loading = false;
      });
    } catch (e) {
      debugPrint('[SLEEP_UI] session load failed: $e');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '수면 데이터를 불러오지 못했습니다. 다시 시도해 주세요.';
      });
    }
  }

  Future<String> _safeMessage(Future<String?> future, String label) async {
    try {
      final result = await future.timeout(const Duration(seconds: 5));
      return result ?? '-';
    } catch (_) {
      return '-';
    }
  }

  Future<String> _loadSleepMessages() async {
    final results = await Future.wait<String>([
      _safeMessage(getTotalSleepMessageFromDb(), "total"),
      _safeMessage(getAwakeCountMessageFromDb(), "awake"),
      _safeMessage(getBedtimeRegularityMessageFromDb(), "regularity"),
    ]);

    return "총 수면 시간: ${results[0]}\n깸 횟수: ${results[1]}\n취침 규칙성: ${results[2]}";
  }

  static String _hm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return BackgroundLayout(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SubAppBar(title: "수면"),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                if (_error != null) _buildErrorCard(),
                ..._buildNightView(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorCard() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: HealthMessageCard(message: _error!),
    );
  }

  List<Widget> _buildNightView() {
    final night = _night;
    final hm = night?.hm;
    return [
      RealTimeDataCard(
        dataType: DataType.Sleep,
        iconSvgPath: "assets/icons/sleep.svg",
        realTime: _loading
            ? "대기 중"
            : night == null
                ? "지난 밤 수면 없음"
                : '취침 ${_hm(night.bedtimeLocal)} · 기상 ${_hm(night.wakeLocal)}',
        realTimeData: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            LocalText(
              hm?.$1.toString() ?? "-",
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: AppFontWeight.semiBold,
              ),
            ),
            const SizedBox(width: 4),
            LocalText(
              "h",
              style: TextStyle(
                color: AppColors.lightGray,
                fontSize: 16,
                fontWeight: AppFontWeight.regular,
              ),
            ),
            const SizedBox(width: 8),
            LocalText(
              hm?.$2.toString() ?? "-",
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: AppFontWeight.semiBold,
              ),
            ),
            const SizedBox(width: 4),
            LocalText(
              "m",
              style: TextStyle(
                color: AppColors.lightGray,
                fontSize: 16,
                fontWeight: AppFontWeight.regular,
              ),
            ),
          ],
        ),
        isButtonExist: false,
      ),
      const SizedBox(height: 16),
      FutureBuilder<String>(
        future: _sleepMessageFuture,
        builder: (context, snapshot) {
          if (_sleepMessageFuture == null ||
              snapshot.connectionState == ConnectionState.waiting) {
            return HealthMessageCard(message: "Loading...");
          } else if (snapshot.hasError) {
            return HealthMessageCard(message: "Error loading message");
          } else {
            return HealthMessageCard(message: snapshot.data ?? "");
          }
        },
      ),
      const SizedBox(height: 16),
      HealthChartCard(
        unit: "",
        selectedRange: _selectedRange,
        onChanged: (range) => setState(() => _selectedRange = range),
        barType: GraphType.stackedBar,
        intervalYFunc: calculateIntervalY,
        dataType: DataType.Sleep,
        sleepKind: SleepSessionKind.night,
        widget: _stageLegend(),
      ),
    ];
  }

  Widget _stageLegend() {
    Widget item(Color color, String label) => Row(
          children: [
            Container(color: color, width: 16, height: 16),
            const SizedBox(width: 8),
            LocalText(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ],
        );

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Row(
        children: [
          const SizedBox(width: 12),
          item(const Color(0xFFBB8EFA), "얕은 수면"),
          const SizedBox(width: 12),
          item(AppColors.purple, "렘 수면"),
          const SizedBox(width: 12),
          item(const Color(0xFF500EAD), "깊은 수면"),
        ],
      ),
    );
  }
}
