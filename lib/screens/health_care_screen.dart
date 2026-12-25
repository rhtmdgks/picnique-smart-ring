import 'dart:async';
import 'package:intl/intl.dart';
import '../db/app_db.dart' show HeartDetail;
import '../features/analysis/analysis_preview.dart';
import '../widgets/healthcare/heart_summary.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/cupertino.dart' show CupertinoSliverRefreshControl;
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import '../widgets/picnique_ui.dart';
import '../widgets/health_refresh_action.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/util/BLEUtil.dart';
import 'package:provider/provider.dart'; // deviceAddress를 Provider에서 가져오는 경우
import 'package:picnique_rosary_healthcare_smartring/services/ring_background_sync.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_live_metrics.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_live_activity.dart';

import '../providers/ring.dart';
import '../integrations/rwfit/ring_backend.dart';
import '../integrations/rwfit/rwfit_session.dart';

class HealthCareScreen extends StatefulWidget {
  const HealthCareScreen({super.key});

  @override
  State<HealthCareScreen> createState() => _HealthCareScreenState();
}

class _HealthCareScreenState extends State<HealthCareScreen> {
  int? _stressScore;
  (int? h, int? m)? _sleep;
  List<HeartDetail> _heartSamples = const [];
  int? _spo2;
  int? _calories;
  int? _walk;
  double? _dist;

  bool _loading = true;
  String? _error;
  bool _isConnected = false;
  int _loadRequest = 0;

  Ring? _ring;
  RingSyncController? _sync;
  int _lastHistoryRevision = 0;
  RingSyncStatus _lastSyncStatus = RingSyncStatus.idle;

  @override
  void initState() {
    super.initState();
    _loadAll(replaceMetrics: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ring = context.read<Ring>()..addListener(_onRingChanged);
      _sync = context.read<RingSyncController>()..addListener(_onSyncChanged);
      _lastSyncStatus = _sync!.status;
      _lastHistoryRevision = _sync!.historyRevision;
    });
  }

  @override
  void dispose() {
    _ring?.removeListener(_onRingChanged);
    _sync?.removeListener(_onSyncChanged);
    super.dispose();
  }

  // 연결 상태가 바뀌면 배너 갱신 + 데이터 재조회
  void _onRingChanged() {
    final connected = _ring?.isConnected ?? false;
    if (connected != _isConnected && mounted) {
      _isConnected = connected;
      if (!_refreshing) _loadAll();
    }
  }

  // 백그라운드 동기화 완료 시 최신 데이터로 갱신
  void _onSyncChanged() {
    final status = _sync?.status ?? RingSyncStatus.idle;
    // A native inbox commit may arrive after syncFinish or without a transfer.
    final revision = _sync?.historyRevision ?? 0;
    final committed = revision != _lastHistoryRevision;
    _lastHistoryRevision = revision;
    if (committed && status != RingSyncStatus.syncing && mounted && !_refreshing) {
      _lastSyncStatus = status;
      unawaited(_loadAll(replaceMetrics: true));
    } else if (status != _lastSyncStatus) {
      _lastSyncStatus = status;
      if ((status == RingSyncStatus.done || status == RingSyncStatus.error) &&
          mounted &&
          !_refreshing) {
        unawaited(_loadAfterSync(status));
      }
    }
  }

  Future<void> _loadAfterSync(RingSyncStatus status) async {
    await _loadAll(replaceMetrics: status == RingSyncStatus.done);
    if (mounted && !_refreshing && _sync?.status == RingSyncStatus.error) {
      setState(() => _error = '스마트링 기록을 가져오지 못했습니다.');
    }
  }

  bool _refreshing = false;
  Future<void> _refreshFromUser() async {
    if (_refreshing) return;
    setState(() {
      _refreshing = true;
      _error = null;
    });
    String? failure;
    final session = RingBackend.rwfit;
    var refreshed = false;
    if (session != null) {
      try {
        await context.read<RingSyncController>().refreshFromUser();
        refreshed = true;
      } on RingHistoryRefreshUnavailable catch (blocked) {
        failure = blocked.message;
      } catch (_) {
        failure = '스마트링 기록을 가져오지 못했습니다.';
      }
    }
    if (!mounted) return;
    if (failure == null) await _loadAll(replaceMetrics: refreshed);
    if (mounted) {
      setState(() {
        _refreshing = false;
        _error = failure ?? _error;
      });
    }
  }

  Future<void> _loadAll({bool replaceMetrics = false}) async {
    if (!mounted) return;
    final request = ++_loadRequest;
    final metrics = context.read<HealthLiveMetrics>();
    final revision = metrics.manualRevision;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // deviceAddress 확보 (Provider 사용 가정)
      try {
        final ring = context.read<Ring>();
        _isConnected = ring.isConnected;
      } catch (_) {
        // Provider 미존재 시 무시 (수면 데이터는 표시 못할 수 있음)
      }

      final futures = <Future>[];

      final fStress = BleRepository.getLatestStress();
      futures.add(fStress);

      Future<(int?, int?)>? fSleep;
      // 야간 주 수면만 — 낮잠은 합산하지 않는다.
      fSleep = BleRepository.getTodayNightSleepHM();
      futures.add(fSleep);

      final fHr = BleRepository.recentHeartSamples();
      futures.add(fHr);

      final fSp = BleRepository.getLatestSpO2();
      futures.add(fSp);

      final session = RingBackend.rwfit;
      final device = session?.device ?? session?.savedDevice;
      final fSport = () async {
        if (session != null && device != null) {
          final totals = await session.store.activityTotals(
            session.identity(device),
            DateTime.now(),
          );
          if (totals != null) return totals;
        }
        return BleRepository.getTodaySportFromDetail(nullWhenEmpty: true);
      }();
      futures.add(fSport);

      final results = await Future.wait(futures);

      if (!mounted || request != _loadRequest) return;
      // 결과 인덱싱
      int idx = 0;
      final stress = results[idx++] as int?;
      (int?, int?)? sleep;
      sleep = results[idx++] as (int?, int?)?;
      final heartSamples = results[idx++] as List<HeartDetail>;
      final hr = heartSamples.firstOrNull?.bpm;
      final sp = results[idx++] as int?;

      final calories = results[idx]?['calorie'];
      final walk = results[idx]?['totalSteps'];
      final dist = results[idx]?['walkDistance'];
      double? distKm;
      if (dist != null) {
        distKm = dist / 1000.0;
      } else {
        distKm = null;
      }

      setState(() {
        _stressScore = stress;
        _sleep = sleep;
        _heartSamples = heartSamples;
        _spo2 = sp;
        _loading = false;
        _calories = calories;
        _walk = walk;
        _dist = distKm;
      });

      if (mounted) {
        metrics.hydrate(
          heartRate: hr,
          spo2: sp,
          stress: stress,
          replaceExisting: replaceMetrics && revision == metrics.manualRevision,
        );
      }
    } catch (_) {
      if (!mounted || request != _loadRequest) return;
      setState(() {
        _error = '저장된 기록을 불러오지 못했어요.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ring = context.watch<Ring>();
    final live = context.watch<RingLiveActivity>();
    final metrics = context.watch<HealthLiveMetrics>();

    final useLiveSport = ring.isConnected && live.isTracking;
    final displaySteps = useLiveSport ? live.steps : _walk;
    final displayCalories = useLiveSport ? live.calories : _calories;
    final displayDistKm = useLiveSport ? live.distanceMeters / 1000.0 : _dist;

    final heartRate = _heartSamples.firstOrNull?.bpm ?? metrics.heartRate;
    final spo2 = metrics.spo2 ?? _spo2;
    final stressScore = metrics.stress ?? _stressScore;

    final locale = Localizations.localeOf(context).toLanguageTag();
    final digits = NumberFormat.decimalPattern(locale);
    final km = NumberFormat('0.##', locale);
    final sync = context.watch<RingSyncController>();
    final syncing = sync.isSyncing;
    final slept = (_sleep?.$1 ?? 0) + (_sleep?.$2 ?? 0) > 0;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        CupertinoSliverRefreshControl(onRefresh: _refreshFromUser),
        SliverPadding(
          padding: mainTabInsets(context),
          sliver: SliverList.list(
            children: [
              if (analysisPreviewEnabled) const AnalysisPreview(),
              if (!ring.isConnected)
                PicRow(
                  '연결하기',
                  subtitle: '연결된 스마트링 없음',
                  inset: 0,
                  icon: sh.LucideIcons.bluetooth,
                  onPressed: () async {
                    await Navigator.of(
                      context,
                    ).pushNamed('/connect-ring-setting');
                    if (mounted) await _loadAll();
                  },
                ),
              if (sync.historyPending && !syncing && !_refreshing)
                Padding(
                  key: const ValueKey('rwfit-history-pending'),
                  padding: const EdgeInsets.only(top: 12),
                  child: Semantics(
                    liveRegion: true,
                    child: LocalText('일부 자동 측정 기록을 아직 확인하지 못했어요.', style: detailStyle),
                  ),
                ),
              if (_error != null || (_loading && !syncing && !_refreshing))
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Semantics(
                    liveRegion: true,
                    child: LocalText(_error ?? '대기 중', style: detailStyle),
                  ),
                ),
              LayoutBuilder(
                builder: (context, box) {
                  final heading = Semantics(
                    header: true,
                    child: const LocalText('건강 지표', style: titleStyle),
                  );
                  final refresh = HealthRefreshAction(
                    key: const ValueKey('health-refresh-action'),
                    label: syncing || _refreshing ? '불러오는 중' : '새로고침',
                    busy: syncing,
                    onPressed: syncing || _loading || _refreshing
                        ? null
                        : _refreshFromUser,
                  );
                  if (MediaQuery.textScalerOf(context).scale(16) >= 24 ||
                      box.maxWidth < 258) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [heading, refresh],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: heading),
                      refresh,
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              PicPanel(
                key: const ValueKey('health-vitals-group'),
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    HeartSummary(
                      value: heartRate,
                      samples: _heartSamples,
                      onPressed: () async {
                        await Navigator.pushNamed(
                          context,
                          '/health-heart-rate-detail',
                        );
                        if (mounted) await _loadAll();
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Column(
                        children: [
                          _MetricTile(
                            '스트레스',
                            stressScore == null || stressScore <= 0
                                ? null
                                : digits.format(stressScore),
                            contextLabel: '링 추정 점수',
                            icon: sh.LucideIcons.activity,
                            color: const Color(0xffdfbbb0),
                            route: '/health-care-stress-detail',
                          ),
                          const sh.Divider(),
                          _MetricTile(
                            '혈중산소포화도',
                            spo2 != null && spo2 > 0 && spo2 <= 100
                                ? '$spo2 %'
                                : null,
                            icon: sh.LucideIcons.droplets,
                            color: const Color(0xffa2ccc8),
                            route: '/health-oxygen-detail',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Semantics(
                header: true,
                child: const LocalText('일상 기록', style: titleStyle),
              ),
              const SizedBox(height: 12),
              _SummaryModule(
                key: const ValueKey('health-activity-section'),
                label: '활동',
                contextLabel: '오늘',
                icon: sh.LucideIcons.footprints,
                color: const Color(0xffc5dac0),
                route: '/health-care-activity-detail',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (displaySteps != null)
                      Wrap(
                        spacing: 7,
                        crossAxisAlignment: WrapCrossAlignment.end,
                        children: [
                          Text(
                            digits.format(displaySteps),
                            style: titleStyle.copyWith(
                              fontSize: 32,
                              height: 1.16,
                            ),
                          ),
                          LocalText('걸음', style: bodyStyle),
                        ],
                      )
                    else
                      const LocalText('데이터 없음', style: detailStyle),
                    if (displaySteps != null ||
                        displayDistKm != null ||
                        displayCalories != null) ...[
                      const SizedBox(height: 16),
                      const sh.Divider(),
                      const SizedBox(height: 12),
                      LayoutBuilder(
                        builder: (context, box) {
                          final distance = _ActivityFact(
                            '거리',
                            displayDistKm == null
                                ? null
                                : '${km.format(displayDistKm)} km',
                          );
                          final calories = _ActivityFact(
                            '칼로리',
                            displayCalories == null
                                ? null
                                : '${km.format(displayCalories / 1000)} kcal',
                          );
                          return MediaQuery.textScalerOf(context).scale(16) >
                                      22 ||
                                  box.maxWidth < 232
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    distance,
                                    const SizedBox(height: 12),
                                    calories,
                                  ],
                                )
                              : Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: distance),
                                    Expanded(child: calories),
                                  ],
                                );
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              PicPanel(
                key: const ValueKey('health-sleep-section'),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _MetricTile(
                  '수면',
                  slept
                      ? '${digits.format(_sleep!.$1)} h  ${digits.format(_sleep!.$2)} m'
                      : null,
                  icon: sh.LucideIcons.moon,
                  color: const Color(0xffbcc9e3),
                  route: '/health-care-sleep-detail',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile(
    this.label,
    this.value, {
    required this.icon,
    required this.color,
    required this.route,
    this.contextLabel,
  });
  final String label, route;
  final String? value, contextLabel;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.textScalerOf(context).scale(16) >= 22;
    final reading = value == null
        ? const LocalText('데이터 없음', style: detailStyle)
        : Text(value!, style: rowStyle.copyWith(fontSize: 19));
    final title =
        large &&
            label == '혈중산소포화도' &&
            Localizations.localeOf(context).languageCode == 'ko'
        ? Semantics(
            label: label,
            excludeSemantics: true,
            child: Wrap(
              spacing: 6,
              children: const [
                Text('혈중', style: rowStyle),
                Text('산소포화도', style: rowStyle),
              ],
            ),
          )
        : LocalText(label, style: rowStyle);
    final titleWithContext = contextLabel == null || value == null
        ? title
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title,
              const SizedBox(height: 3),
              LocalText(contextLabel!, style: detailStyle),
            ],
          );
    return sh.GhostButton(
      density: sh.ButtonDensity.compact,
      onPressed: () => Navigator.pushNamed(context, route),
      disableTransition: MediaQuery.disableAnimationsOf(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: PicIcon(icon, color: color, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (large) ...[
                    titleWithContext,
                    const SizedBox(height: 6),
                    reading,
                  ] else
                    Row(
                      children: [
                        Expanded(child: titleWithContext),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: reading,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(width: 9),
            const Padding(
              padding: EdgeInsets.only(top: 3),
              child: PicIcon(
                sh.LucideIcons.chevronRight,
                size: 15,
                color: secondaryInk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryModule extends StatelessWidget {
  const _SummaryModule({
    super.key,
    required this.label,
    required this.contextLabel,
    required this.icon,
    required this.color,
    required this.route,
    required this.child,
  });
  final String label, route, contextLabel;
  final IconData icon;
  final Color color;
  final Widget child;
  @override
  Widget build(BuildContext context) => PicPanel(
    padding: EdgeInsets.zero,
    child: sh.GhostButton(
      density: sh.ButtonDensity.compact,
      onPressed: () => Navigator.pushNamed(context, route),
      disableTransition: MediaQuery.disableAnimationsOf(context),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                PicIcon(icon, color: color, size: 21),
                const SizedBox(width: 9),
                Expanded(
                  child: Wrap(
                    spacing: 9,
                    runSpacing: 3,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      LocalText(label, style: rowStyle),
                      LocalText(contextLabel, style: detailStyle),
                    ],
                  ),
                ),
                const PicIcon(
                  sh.LucideIcons.chevronRight,
                  color: secondaryInk,
                  size: 16,
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    ),
  );
}

class _ActivityFact extends StatelessWidget {
  const _ActivityFact(this.label, this.value);
  final String label;
  final String? value;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      LocalText(label, style: detailStyle),
      const SizedBox(height: 3),
      LocalText(value ?? '데이터 없음', style: rowStyle),
    ],
  );
}
