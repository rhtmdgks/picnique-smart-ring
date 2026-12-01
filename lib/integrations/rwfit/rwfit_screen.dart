import '../../widgets/picnique_ui.dart';
import '../../widgets/health_refresh_action.dart';
import '../../widgets/setting/ring_figure.dart';

import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:rwfit_ble/rwfit_ble.dart';

import '../../l10n/picnique_locale.dart';
import 'rwfit_session.dart';

/// The existing ring connection layout, fed only by RWFit scan results.
class RwfitScreen extends StatefulWidget {
  const RwfitScreen({super.key, required this.session});

  final RwfitSession session;

  @override
  State<RwfitScreen> createState() => _RwfitScreenState();
}

class _RwfitScreenState extends State<RwfitScreen> {
  bool _starting = false;
  String? _pendingName;
  String? _failure;
  bool _closedOnConnection = false;

  @override
  void initState() {
    super.initState();
    widget.session.enterPicker();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_scan());
    });
  }

  @override
  void dispose() {
    // Leaving the screen stops discovery, never a successful connection.
    final session = widget.session;
    // Provider can rebuild only after Flutter finishes unmounting this route.
    unawaited(
      Future<void>.microtask(() async {
        try {
          await session.stopDiscovery();
        } finally {
          session.leavePicker();
        }
      }).catchError((Object _) {}),
    );
    super.dispose();
  }

  Future<void> _scan() async {
    if (_starting || _pendingName != null || widget.session.scanInProgress) {
      return;
    }
    setState(() {
      _starting = true;
      _failure = null;
    });
    try {
      await widget.session.scan();
    } catch (e) {
      if (mounted) {
        setState(
          () => _failure = e is StateError
              ? e.message
              : '스마트링 검색을 시작하지 못했어요. 블루투스 상태를 확인해 주세요.',
        );
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  String _name(BleDevice device) =>
      device.name.trim().isEmpty ? '(이름 없음)' : device.name;

  Future<void> _connect(
    BleDevice device, {
    required bool fromRecent,
    required bool useSavedTransport,
  }) async {
    if (_pendingName != null || _starting) return;
    setState(() {
      _pendingName = _name(device);
      _failure = null;
    });
    final session = widget.session;
    void closeIfConfirmed() {
      if (!mounted ||
          _closedOnConnection ||
          !session.isReadyFor(device) ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      _closedOnConnection = true;
      Navigator.of(context).pop();
    }

    try {
      await session.connect(
        device,
        reconnect: useSavedTransport,
        fromRecent: fromRecent,
        canStart: () => mounted && ModalRoute.of(context)?.isCurrent == true,
        onReady: closeIfConfirmed,
      );
      if (!mounted || _closedOnConnection) return;
      if (session.isReadyFor(device)) {
        closeIfConfirmed();
      } else {
        setState(() => _failure = '연결에 실패했습니다. 다시 시도해 주세요.');
      }
    } on RingReconnectPreparationTimeout {
      if (mounted && !_closedOnConnection) {
        setState(() => _failure = '이전 연결을 정리하지 못했어요. 잠시 후 다시 시도해 주세요.');
      }
    } catch (_) {
      if (mounted && !_closedOnConnection) {
        setState(() => _failure = '연결에 실패했습니다. 다시 시도해 주세요.');
      }
    } finally {
      if (mounted && !_closedOnConnection) setState(() => _pendingName = null);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.session,
    builder: (context, _) {
      final session = widget.session;
      String identityOf(BleDevice device) =>
          session.identity(device).trim().toLowerCase();
      final discovered = {
        for (final device in session.devices) identityOf(device): device,
      };
      final saved = session.savedDevice;
      final savedIdentity = saved == null ? null : identityOf(saved);
      final rows = {...discovered};
      if (saved != null) rows.putIfAbsent(savedIdentity!, () => saved);
      final scanning = _starting || session.scanInProgress;
      final connecting = _pendingName != null;
      final preparing = connecting && session.preparingRecentConnection;
      final canChoose = !connecting && !_starting && !session.connecting;
      final scanError = session.scanError;
      final failure = _failure ?? scanError;
      final status = preparing
          ? '연결 준비 중'
          : connecting
          ? '스마트링 연결 중'
          : scanning
          ? '스마트링 검색 중'
          : scanError != null
          ? '스마트링 검색 오류'
          : session.scanCompleted
          ? '탐색을 마쳤어요'
          : '연결할 스마트링을 선택해 주세요';
      return PicPage(
        header: const PicHeading('스마트링 연결'),
        body: ListView(
          padding: pageInsets,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: HealthRefreshAction(
                key: const ValueKey('rwfit-rescan-action'),
                label: scanning ? '탐색 중' : '다시 탐색',
                busy: scanning,
                onPressed: scanning || connecting || session.connecting
                    ? null
                    : _scan,
              ),
            ),
            const SizedBox(height: 8),
            PicPanel(
              color: preparing ? porcelain : panelColor,
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Center(child: RingFigure(width: 152)),
                  const SizedBox(height: 24),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (preparing) ...[
                        ExcludeSemantics(
                          child: SizedBox.square(
                            dimension: 42,
                            child: Center(
                              child: MediaQuery.disableAnimationsOf(context)
                                  ? const PicIcon(
                                      sh.LucideIcons.hourglass,
                                      color: plumInk,
                                      size: 20,
                                    )
                                  : const sh.ComponentTheme(
                                      data: sh.CircularProgressIndicatorTheme(
                                        size: 32,
                                        color: plum,
                                        backgroundColor: Color(0xffc8b7d4),
                                        strokeWidth: 3,
                                      ),
                                      child: sh.CircularProgressIndicator(),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: LocalText(
                            status,
                            style: titleStyle.copyWith(
                              fontSize: 24,
                              letterSpacing: -.4,
                              color: preparing ? plumInk : null,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (connecting && _pendingName != null)
                    Text(
                      _pendingName!,
                      style: detailStyle.copyWith(
                        color: preparing ? mutedPlum : null,
                      ),
                    ),
                  if (preparing) ...[
                    const SizedBox(height: 8),
                    LocalText(
                      '이전 연결 정리가 끝나면 자동으로 연결해요.',
                      style: detailStyle.copyWith(color: mutedPlum),
                    ),
                  ],
                  if (failure != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Semantics(
                        liveRegion: true,
                        child: LocalText(failure, style: bodyStyle),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (rows.isEmpty)
              LocalText(
                scanning ? '주변 스마트링을 찾고 있어요' : '아직 발견된 스마트링이 없어요',
                style: detailStyle,
              )
            else
              for (final entry in rows.entries)
                _ScanResult(
                  key: ValueKey('rwfit-scan-device-${entry.key}'),
                  device: entry.value,
                  name: _name(entry.value),
                  saved: entry.key == savedIdentity,
                  onPressed: canChoose
                      ? () => _connect(
                          entry.value,
                          fromRecent: entry.key == savedIdentity,
                          useSavedTransport: !discovered.containsKey(entry.key),
                        )
                      : null,
                ),
            const sh.Divider(),
          ],
        ),
      );
    },
  );
}

class _ScanResult extends StatelessWidget {
  const _ScanResult({
    super.key,
    required this.device,
    required this.name,
    required this.saved,
    required this.onPressed,
  });

  final BleDevice device;
  final String name;
  final bool saved;
  final VoidCallback? onPressed;

  static final _macAddress = RegExp(r'^(?:[0-9A-F]{2}:){5}[0-9A-F]{2}$');
  static const _unavailableMacs = {
    '00:00:00:00:00:00',
    '02:00:00:00:00:00',
    'FF:FF:FF:FF:FF:FF',
  };

  @override
  Widget build(BuildContext context) {
    // Only an SDK-reported MAC belongs in the scan row. The SDK still
    // receives the original BleDevice, including a UUID when it needs one.
    final mac = device.mac.trim().toUpperCase();
    final hasMac = _macAddress.hasMatch(mac) && !_unavailableMacs.contains(mac);
    final macLabel = picniqueTr(context, 'MAC 주소');
    final displayName = device.name.trim().isEmpty
        ? picniqueTr(context, name)
        : device.name;
    final status = saved
        ? picniqueTr(context, '최근 연결한 기기')
        : '${device.rssi} dBm';
    return Semantics(
      button: true,
      label: hasMac
          ? '$displayName, $macLabel, $mac, $status'
          : saved
          ? '$displayName, $status'
          : displayName,
      enabled: onPressed != null,
      onTap: onPressed,
      excludeSemantics: true,
      child: sh.GhostButton(
        onPressed: onPressed,
        disableTransition: MediaQuery.disableAnimationsOf(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                const PicIcon(sh.LucideIcons.bluetooth),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(displayName, style: rowStyle),
                      if (hasMac) Text('$macLabel: $mac', style: detailStyle),
                      if (hasMac || saved) Text(status, style: detailStyle),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const PicIcon(sh.LucideIcons.chevronRight, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
