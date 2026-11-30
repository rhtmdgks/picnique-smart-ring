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

  Future<void> _connect(BleDevice device, {required bool saved}) async {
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
        reconnect: saved,
        onReady: closeIfConfirmed,
      );
      if (!mounted || _closedOnConnection) return;
      if (session.isReadyFor(device)) {
        closeIfConfirmed();
      } else {
        setState(() => _failure = '연결에 실패했습니다. 다시 시도해 주세요.');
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
      final rows = <String, BleDevice>{
        for (final device in session.devices) session.identity(device): device,
      };
      final saved = session.savedDevice;
      if (saved != null) rows.putIfAbsent(session.identity(saved), () => saved);
      final scanning = _starting || session.scanInProgress;
      final connecting = _pendingName != null;
      final scanError = session.scanError;
      final failure = _failure ?? scanError;
      final status = connecting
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
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Center(child: RingFigure(width: 152)),
                  const SizedBox(height: 24),
                  Semantics(
                    liveRegion: true,
                    child: LocalText(
                      status,
                      style: titleStyle.copyWith(
                        fontSize: 24,
                        letterSpacing: -.4,
                      ),
                    ),
                  ),
                  if (connecting && _pendingName != null)
                    Text(_pendingName!, style: detailStyle),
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
              Column(
                children: [
                  for (final device in rows.values)
                    _ScanResult(
                      device: device,
                      name: _name(device),
                      saved:
                          saved != null &&
                          session.identity(saved) == session.identity(device),
                      onPressed: connecting || _starting || session.connecting
                          ? null
                          : () => _connect(
                              device,
                              saved: !session.devices.contains(device),
                            ),
                    ),
                ],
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
      label: hasMac ? '$displayName, $macLabel, $mac, $status' : displayName,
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
                      if (hasMac) ...[
                        Text('$macLabel: $mac', style: detailStyle),
                        Text(status, style: detailStyle),
                      ],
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
