import 'dart:async';
import 'dart:math' as math;
import 'package:intl/intl.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import '../../widgets/picnique_ui.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/ring.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/util/TouchCounter.dart';
import 'package:provider/provider.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';

class CatholicRosaryScreen extends StatefulWidget {
  const CatholicRosaryScreen({super.key});

  @override
  State<CatholicRosaryScreen> createState() => _CatholicRosaryScreenState();
}

class _CatholicRosaryScreenState extends State<CatholicRosaryScreen>
    with WidgetsBindingObserver {
  final touchCounter = RingTouchController();
  DateTime? _sessionStart;
  RosarySession? _pendingDedication;
  Future<void>? _transition;
  bool get _changing => _transition != null;
  bool get _isRecording => _sessionStart != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshPendingDedication();
  }

  bool get _canDedicate =>
      !_isRecording &&
      _pendingDedication != null &&
      _pendingDedication!.tapCount > 0;

  Future<void> _refreshPendingDedication() async {
    try {
      final pending = await DbManager.I.appDB.latestUndedicatedRosarySession();
      if (!mounted) return;
      setState(() => _pendingDedication = pending);
    } catch (e) {
      debugPrint('Failed to load pending WYD dedication: $e');
    }
  }

  Future<void> _handleWydDedication() async {
    final pending = _pendingDedication;
    if (!_canDedicate || pending == null) return;
    final confirmed = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: picniqueTr(context, '취소'),
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 150),
      pageBuilder: (ctx, _, _) => SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: PicPanel(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const LocalText('WYD 봉헌하기', style: titleStyle),
                  const SizedBox(height: 12),
                  LocalText(
                    '기록하신 ${pending.tapCount}단을\n2027 서울 세계청년대회(WYD)에 봉헌하시겠습니까?',
                    style: bodyStyle,
                  ),
                  const SizedBox(height: 18),
                  PicAction(
                    '봉헌하기',
                    primary: true,
                    onPressed: () => Navigator.pop(ctx, true),
                  ),
                  const SizedBox(height: 8),
                  PicAction('취소', onPressed: () => Navigator.pop(ctx, false)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final ok = await DbManager.I.appDB.markRosarySessionWydDedicated(
        pending.id,
      );
      if (!mounted) return;
      if (!ok) {
        picMessage(context, '봉헌 처리에 실패했습니다. 다시 시도해 주세요.');
        return;
      }

      setState(() => _pendingDedication = null);
      picMessage(context, '${pending.tapCount}단이 WYD에 봉헌되었습니다.\n감사합니다.');
    } catch (e) {
      debugPrint('WYD dedication failed: $e');
      if (!mounted) return;
      picMessage(context, '봉헌 처리 중 오류가 발생했습니다.');
    }
  }

  Future<void> _changeRecording() async {
    if (_changing) return;
    final operation = _updateRecording();
    setState(() {
      _transition = operation;
    });
    try {
      await operation;
    } finally {
      if (mounted) setState(() => _transition = null);
    }
  }

  Future<void> _updateRecording() async {
    if (_isRecording) {
      await _finishSession();
      return;
    }
    await touchCounter.start(
      ring: context.read<Ring>(),
      acceptRingTap: () =>
          mounted && _isRecording && ModalRoute.of(context)?.isCurrent == true,
    );
    if (!mounted) return;
    if (touchCounter.isListening) {
      setState(() => _sessionStart = DateTime.now());
    } else {
      picMessage(context, '스마트링 연결을 확인하거나 다른 작업이 끝난 뒤 다시 시도해 주세요.');
    }
  }

  Future<void> _finishSession() async {
    final start = _sessionStart;
    if (start == null) return;
    _sessionStart = null;
    final end = DateTime.now();
    final taps = touchCounter.tapCount;
    await touchCounter.stop();
    try {
      await DbManager.I.appDB.insertRosarySession(
        RosarySessionsCompanion.insert(
          startAt: start,
          endAt: end,
          tapCount: taps,
        ),
      );
      if (mounted) await _refreshPendingDedication();
    } catch (e) {
      debugPrint('Failed to save rosary session: $e');
      if (mounted) picMessage(context, '기도 기록을 저장하지 못했습니다.');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    touchCounter.setForeground(state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_releaseController());
    super.dispose();
  }

  Future<void> _releaseController() async {
    try {
      await _transition;
      if (_isRecording) {
        await _finishSession();
      } else if (touchCounter.isListening) {
        await touchCounter.stop();
      }
    } finally {
      touchCounter.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context);
    final now = DateTime.now();
    final date = locale.languageCode == 'ko'
        ? DateFormat('yy.MM.dd', 'ko').format(now)
        : DateFormat.yMd(locale.toLanguageTag()).format(now);
    void openHistory() =>
        Navigator.pushNamed(context, '/catholic-rosary-statistics-screen');
    return PicPage(
      header: const PicHeading('묵주기도'),
      body: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final centerY =
              box.maxHeight - MediaQuery.sizeOf(context).height / 2 + 12;
          final band = math.max(w * .96, 2 * (centerY - 48));
          final bottom = math.max(72.0, box.maxHeight - 48 - band);
          return SingleChildScrollView(
            child: ColoredBox(
              color: const Color(0xff1a1028),
              child: Column(
                children: [
                  SizedBox(
                    height: 48,
                    child: Center(
                      child: Semantics(
                        label: picniqueTr(context, '기도 기록'),
                        button: true,
                        child: sh.GhostButton(
                          key: const ValueKey('rosary-history'),
                          density: sh.ButtonDensity.compact,
                          onPressed: openHistory,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  date,
                                  style: _rosaryText.copyWith(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const PicIcon(
                                  sh.LucideIcons.calendarDays,
                                  size: 19,
                                  color: _white,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  ListenableBuilder(
                    listenable: touchCounter,
                    builder: (context, _) {
                      final count = touchCounter.tapCount;
                      final countLabel = picniqueTr(context, '$count 단');
                      final recordLabel = _isRecording
                          ? '기록을 중단하시려면 클릭하세요.'
                          : '기록을 시작하시려면 클릭하세요.';
                      final large =
                          MediaQuery.textScalerOf(context).scale(16) >= 24;
                      return Stack(
                        alignment: Alignment.centerRight,
                        clipBehavior: Clip.none,
                        children: [
                          SizedBox(height: band, width: w),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: Center(
                                child: Transform.translate(
                                  offset: const Offset(0, -12),
                                  child: const SizedBox.shrink(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Color(0xff500ead),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Color(0xff500ead),
                                            blurRadius: 200,
                                            spreadRadius: 100,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: ClipRect(
                                child: ExcludeSemantics(
                                  child: TweenAnimationBuilder<double>(
                                    key: const ValueKey('rosary-beads'),
                                    tween: Tween<double>(
                                      begin: 0,
                                      end: count.toDouble(),
                                    ),
                                    duration:
                                        count == 0 ||
                                            MediaQuery.disableAnimationsOf(
                                              context,
                                            )
                                        ? Duration.zero
                                        : const Duration(milliseconds: 400),
                                    curve: Curves.linear,
                                    builder: (_, progress, _) => CustomPaint(
                                      painter: _OrbitPainter(progress, w * .75),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 12, top: 4),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: math.max(100, w * .75 - 48),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Semantics(
                                      liveRegion: true,
                                      label: countLabel,
                                      excludeSemantics: true,
                                      child: DecoratedBox(
                                        decoration: const BoxDecoration(
                                          border: Border(
                                            bottom: BorderSide(color: _white),
                                          ),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          child: Text(
                                            countLabel,
                                            textAlign: TextAlign.center,
                                            style: _rosaryText.copyWith(
                                              fontSize: 20,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    sh.GhostButton(
                                      key: const ValueKey('rosary-record'),
                                      density: sh.ButtonDensity.compact,
                                      disableTransition:
                                          MediaQuery.disableAnimationsOf(
                                            context,
                                          ),
                                      onPressed: _changing
                                          ? null
                                          : _changeRecording,
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minWidth: 48,
                                          minHeight: 48,
                                        ),
                                        child: Center(
                                          widthFactor: 1,
                                          heightFactor: 1,
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: const Color(0x66000000),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 4,
                                                  ),
                                              child: LocalText(
                                                recordLabel,
                                                textAlign: TextAlign.center,
                                                style: _rosaryText,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    sh.GhostButton(
                                      key: const ValueKey('rosary-dedicate'),
                                      density: sh.ButtonDensity.compact,
                                      disableTransition:
                                          MediaQuery.disableAnimationsOf(
                                            context,
                                          ),
                                      onPressed: _canDedicate && !_changing
                                          ? _handleWydDedication
                                          : null,
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minHeight: 48,
                                        ),
                                        child: Opacity(
                                          opacity: _canDedicate ? 1 : 0.4,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Image.asset(
                                                'assets/images/WYD_logo.jpg',
                                                width: 40,
                                                height: 40,
                                                fit: BoxFit.cover,
                                                excludeFromSemantics: true,
                                              ),
                                              SizedBox(width: large ? 8 : 16),
                                              const Flexible(
                                                child: LocalText(
                                                  'WYD 봉헌하기',
                                                  style: _rosaryText,
                                                ),
                                              ),
                                              const PicIcon(
                                                sh.LucideIcons.chevronRight,
                                                size: 22,
                                                color: _white,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  Container(
                    height: bottom,
                    alignment: Alignment.bottomRight,
                    padding: const EdgeInsets.only(bottom: 16, right: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      mainAxisSize: MainAxisSize.max,
                      children: [
                        if (_isRecording && RingBackend.rwfit != null)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: ListenableBuilder(
                                listenable: touchCounter,
                                builder: (_, _) => Text(
                                  '${touchCounter.revision} · ${touchCounter.diagnostic}',
                                  key: const ValueKey('rosary-ring-status'),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: _rosaryText.copyWith(fontSize: 12),
                                ),
                              ),
                            ),
                          ),
                        Semantics(
                          label: picniqueTr(context, '1단 추가'),
                          button: true,
                          enabled: _isRecording && !_changing,
                          child: sh.GhostButton(
                            key: const ValueKey('rosary-increment'),
                            density: sh.ButtonDensity.compact,
                            disableTransition: MediaQuery.disableAnimationsOf(
                              context,
                            ),
                            onPressed: _isRecording && !_changing
                                ? touchCounter.increment
                                : null,
                            child: Container(
                              width: 56,
                              height: 56,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _white,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const CustomPaint(
                                size: Size.square(24),
                                painter: _PlayPainter(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

const _white = Color(0xffffffff);
const _rosaryText = TextStyle(
  fontFamily: 'Paperlogy',
  fontSize: 14,
  height: 1.43,
  letterSpacing: .25,
  fontWeight: FontWeight.w400,
  color: _white,
);

class _PlayPainter extends CustomPainter {
  const _PlayPainter();
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(8, 5)
      ..lineTo(19, 12)
      ..lineTo(8, 19)
      ..close(),
    Paint()..color = const Color(0xff000000),
  );
  @override
  bool shouldRepaint(_PlayPainter old) => false;
}

class _OrbitPainter extends CustomPainter {
  const _OrbitPainter(this.position, this.radius);
  final double position, radius;
  @override
  void paint(Canvas canvas, Size size) {
    const beads = 18, step = 2 * math.pi / beads;
    final center = Offset(size.width, size.height / 2);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0x44767676)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    final outline = Paint()
      ..color = _white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final whole = position.floor(), fraction = position - whole;
    final outgoing = (beads ~/ 2 + whole) % beads,
        incoming = (outgoing + 1) % beads;
    for (var i = 0; i < beads; i++) {
      final angle = (i - position) * step;
      final bead =
          center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      final focus = i == outgoing
          ? 1 - fraction
          : i == incoming
          ? fraction
          : 0.0;
      canvas.drawCircle(bead, 16 + 24 * focus, outline);
      if (16 * focus > .1) {
        canvas.drawCircle(
          bead,
          16 * focus,
          Paint()..color = _white.withValues(alpha: focus),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter old) =>
      old.position != position || old.radius != radius;
}
