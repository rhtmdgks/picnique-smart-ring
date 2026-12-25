import '../l10n/picnique_locale.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import '../widgets/picnique_ui.dart';
import '../l10n/diagnostic_copy.dart';
import '../services/ring_diagnostics.dart';
import '../integrations/rwfit/ring_backend.dart';

class DiagnosticScreen extends StatefulWidget {
  const DiagnosticScreen({super.key});
  @override
  State<DiagnosticScreen> createState() => _DiagnosticState();
}

class _DiagnosticState extends State<DiagnosticScreen> {
  final log = RingDiagnostics.instance;
  bool busy = false, failed = false;
  List<String> days = [];
  @override
  void initState() {
    super.initState();
    _run(() async {
      if (!log.available) await log.initialize();
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await action();
      if (!log.available) throw StateError('unavailable');
      days = await log.dates();
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _toggle(bool value) => _run(() async {
    await log.toggle(value);
    final s = RingBackend.rwfit;
    if (value && s != null) {
      log.note(Observation.snapshot, ready: s.ready, linked: s.connected);
    }
  });

  void _confirm(List<String> selected, {bool erase = false}) async {
    final c = DiagnosticCopy.of(context);
    final ok = await Navigator.of(context).push<bool>(
      PicRoute<bool>(
        builder: (ctx) => PicPage(
          header: PicHeading(erase ? c.erase : c.review),
          body: ListView(
            padding: pageInsets,
            children: [
              Text(erase ? c.erase : c.warning, style: bodyStyle),
              const SizedBox(height: 16),
              if (!erase)
                PicPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final key in selected)
                        Text('Picnique-$key.txt', style: detailStyle),
                    ],
                  ),
                ),
              const SizedBox(height: 18),
              PicAction(
                erase ? c.erase : c.share,
                primary: true,
                centerContent: true,
                onPressed: () => Navigator.pop(ctx, true),
              ),
              PicAction(
                c.cancel,
                quiet: true,
                onPressed: () => Navigator.pop(ctx, false),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true && mounted) {
      await _run(() => erase ? log.clear() : log.share(selected));
    }
  }

  void _view(String key) async {
    List<Map<String, dynamic>> rows = [];
    await _run(() async {
      rows = await log.read(key);
    });
    if (!mounted || failed || rows.isEmpty) return;
    final c = DiagnosticCopy.of(context);
    await Navigator.of(context).push(
      PicRoute<void>(
        builder: (ctx) => PicPage(
          header: PicHeading(key),
          body: ListView.builder(
            padding: pageInsets,
            itemCount: rows.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PicAction(
                      c.send,
                      primary: true,
                      centerContent: true,
                      onPressed: () => _confirm([key]),
                    ),
                    const SizedBox(height: 14),
                    Text(c.unknown, style: detailStyle),
                    const SizedBox(height: 16),
                  ],
                );
              }
              return _Entry(rows[rows.length - i]);
            },
          ),
        ),
      ),
    );
    if (mounted) _run(() async {});
  }

  @override
  Widget build(BuildContext context) {
    final c = DiagnosticCopy.of(context);
    final today = DateTime.parse('${RingDiagnostics.day(log.now())}T00:00:00Z');
    final recent = days.where((key) {
      final age = today.difference(DateTime.parse('${key}T00:00:00Z')).inDays;
      return age >= 0 && age < 14;
    }).toList();
    return PicPage(
      header: PicHeading(c.title),
      body: ListView(
        padding: pageInsets,
        children: [
          PicPanel(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PicToggleRow(
                  c.toggle,
                  inset: 4,
                  value: log.enabled,
                  onChanged: busy || !log.available ? null : _toggle,
                ),
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(c.notice, style: detailStyle),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(c.unknown, style: detailStyle),
          if (failed || log.hasLoss)
            Text(c.error, style: bodyStyle.copyWith(color: accentColor)),
          const SizedBox(height: 20),
          if (days.isNotEmpty) ...[
            PicAction(
              c.send,
              primary: true,
              centerContent: true,
              icon: sh.LucideIcons.share,
              onPressed: busy ? null : () => _confirm(days),
            ),
            if (recent.isNotEmpty && recent.length != days.length)
              PicAction(
                '${c.send} · ${c.recent}',
                quiet: true,
                onPressed: busy ? null : () => _confirm(recent),
              ),
            const SizedBox(height: 18),
          ],
          PicRow(
            c.logs,
            inset: 0,
            trailing: const PicIcon(sh.LucideIcons.refreshCw),
            onPressed: busy
                ? null
                : () => _run(() async {
                    if (!log.available) await log.initialize();
                  }),
          ),
          if (days.isEmpty && !busy) Text(c.empty, style: detailStyle),
          if (days.isNotEmpty) ...[
            PicPanel(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                children: [
                  for (final key in days)
                    PicRow(
                      key,
                      icon: sh.LucideIcons.calendar,
                      onPressed: busy ? null : () => _view(key),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            PicAction(
              c.erase,
              quiet: true,
              onPressed: busy ? null : () => _confirm(days, erase: true),
            ),
          ],
        ],
      ),
    );
  }
}

const _ko = {
  'enabled': '진단 기록 시작',
  'disabled': '기록 중지',
  'launch': '앱 시작',
  'foreground': '앱으로 돌아옴',
  'background': '앱 비활성화',
  'connected': '블루투스 연결',
  'disconnected': '연결 끊김',
  'sdkManualDisconnect': 'SDK에서 수동 연결 해제 보고',
  'sdkAuthenticationFailed': '링 인증 실패로 재연결 중지',
  'sdkDisconnectUnknown': 'SDK에서 끊김 원인 미제공',
  'historyRetry': '기록 재조회 예약',
  'historyGapOpen': '예상 시각의 기록 미확인',
  'historyGapRecovered': '예상 시각의 기록 저장 확인',
  'historyGapUnverified': '기록 간격 확인 보류',
  'bufferedHistorySaved': '보관함 기록 저장',
  'bufferedHistoryRejected': '유효한 보관함 기록 없음',
  'connecting': '연결 중',
  'linkFailed': '연결 실패',
  'menu': '링 기능 정보 수신',
  'manualDisconnect': '사용자가 연결 해제',
  'snapshot': '기록 시작 시 연결 상태',
  'settingsRead': '설정 조회 요청',
  'settingsReply': '설정 응답',
  'settingsWrite': '설정 쓰기 요청',
  'settingsMismatch': '설정 확인 불일치',
  'settingsFailed': '설정 처리 실패',
  'manualStart': '수동 측정 요청',
  'manualAck': '측정 요청 접수',
  'manualDeviceStarted': '링의 실제 측정 시작 통지',
  'manualSdkTerminal': 'SDK 측정 종료 상태',
  'manualFailure': '측정 실패 구분',
  'sdkSuccess': 'SDK 성공 여부',
  'sdkCode': 'SDK 상태 코드',
  'typedMetric': '지표 지정 여부',
  'historyMetricOutcome': '지표별 수신·저장 결과',
  'metricOutcome': '결과',
  'manualSample': '수동 측정 응답',
  'manualTerminal': '측정 종료 신호',
  'manualEndedWithoutSample': '측정 종료 후 값 미수신',
  'manualNotWorn': '링이 미착용으로 감지',
  'manualComplete': '수동 측정 처리 완료',
  'manualFailed': '수동 측정 처리 실패',
  'stopAck': '중지 요청 접수',
  'stopFailed': '중지 요청 실패',
  'startupRefresh': '앱 시작 시 새로고침',
  'entryRefresh': '헬스케어 새로고침',
  'userRefresh': '직접 새로고침',
  'joined': '진행 중인 요청과 통합',
  'deferred': '동기화 대기',
  'blocked': '새로고침 보류',
  'syncBegin': '동기화 시작',
  'historyRequest': '기록 요청',
  'historyAck': '요청 응답',
  'ignoredResponse': '동기화 밖에서 받은 응답',
  'historyFinish': '링 전송 종료',
  'historyError': '기록 수신 실패',
  'saveFailed': '저장 실패',
  'syncComplete': '전송·저장 처리 종료',
  'syncFailed': '동기화 실패',
  'sync': '동기화',
  'intervalMin': '간격(분)',
  'on': '설정',
  'ready': '준비',
  'linked': '연결',
  'rejected': '제외',
  'timeout': '시간 초과',
  'omitted': '기록 누락',
  'rotated': '순환 저장',
  'clockOrSuspendGap': '시각 변경 또는 일시 중지',
  'manual': '수동 측정',
  'timesOmitted': '시각 생략',
};

class _Entry extends StatelessWidget {
  const _Entry(this.row);
  String _zone(Map<String, dynamic> row) {
    final minutes = row['offsetMin'] as int;
    return '${minutes >= 0 ? "+" : "-"}${(minutes.abs() ~/ 60).toString().padLeft(2, "0")}:${(minutes.abs() % 60).toString().padLeft(2, "0")}';
  }

  String _localTime(int sec, Map<String, dynamic> row) =>
      DateTime.fromMillisecondsSinceEpoch(sec * 1000, isUtc: true)
          .add(Duration(minutes: row['offsetMin']))
          .toIso8601String()
          .substring(0, 16)
          .replaceAll("T", " ");
  final Map<String, dynamic> row;
  @override
  Widget build(BuildContext context) {
    final c = DiagnosticCopy.of(context);
    final ko = PicniqueStrings.of(context).code == 'ko';
    String term(String name) => ko
        ? (_ko[name] ?? name)
        : name.replaceAllMapped(
            RegExp('[A-Z]'),
            (m) => ' ${m[0]!.toLowerCase()}',
          );
    final event = row['event'] as String;
    final label = switch (event) {
      'noSamplesObserved' || 'unobserved' => c.missing,
      'historyResponse' => c.received,
      'duplicateRecord' => c.duplicate,
      'stored' => c.stored,
      _ => term(event),
    };
    final metric = switch (row['metric']) {
      'hr' => '심박수',
      'bo' => '혈중산소포화도',
      'pressure' => '스트레스',
      'sleep' => '수면',
      _ => '',
    };
    final times = (row['sampleUtcSec'] as List?)?.cast<int>() ?? const <int>[];
    final details = [
      if (row['items'] != null) '${c.received} ${row["items"]}',
      if (row['inserted'] != null) '${c.stored} ${row["inserted"]}',
      if (row['duplicates'] != null) '${c.duplicate} ${row["duplicates"]}',
      for (final field in [
        'sync',
        'intervalMin',
        if (row['manual'] == true) 'manual',
        'timesOmitted',
        'on',
        'ready',
        'linked',
        'rejected',
        'timeout',
        'manualFailure',
        'sdkSuccess',
        'sdkCode',
        'typedMetric',
        'metricOutcome',
        'omitted',
        'rotated',
        'clockOrSuspendGap',
      ])
        if (row[field] != null)
          '${term(field)} ${row[field] is bool ? (row[field] ? "✓" : "–") : row[field]}',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: PicPanel(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              row['local'].toString().substring(11, 19),
              style: detailStyle.copyWith(color: accentColor),
            ),
            Wrap(
              spacing: 6,
              children: [
                if (metric.isNotEmpty) LocalText(metric, style: bodyStyle),
                Text(
                  label,
                  style: bodyStyle.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            if (details.isNotEmpty)
              Text(details.join(' · '), style: detailStyle),
            if (times.isNotEmpty)
              Text(
                '${c.time} · UTC${_zone(row)}\n${times.map((sec) => _localTime(sec, row)).join("  ·  ")}',
                style: detailStyle,
              ),
          ],
        ),
      ),
    );
  }
}
