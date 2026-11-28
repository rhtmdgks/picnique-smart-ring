import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rwfit_ble/rwfit_ble.dart';

import '../../screens/layouts/background_layout.dart';
import '../../l10n/picnique_locale.dart';
import '../../widgets/setting/ring_connect_list_card.dart';
import '../../widgets/setting/ring_connect_status_card.dart';
import '../../widgets/setting/ring_connecting_overlay.dart';
import '../../widgets/sub_app_bar.dart';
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_scan());
    });
  }

  @override
  void dispose() {
    // Leaving the screen stops discovery, never a successful connection.
    final session = widget.session;
    // Provider can rebuild only after Flutter finishes unmounting this route.
    unawaited(Future<void>.microtask(session.stopDiscovery)
        .catchError((Object _) {}));
    super.dispose();
  }

  Future<void> _scan() async {
    if (_starting || _pendingName != null) return;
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
    try {
      final session = widget.session;
      if (!session.ready) {
        if (saved) {
          await session.reconnectSaved();
        } else {
          await session.connect(device);
        }
      }
      if (!mounted) return;
      if (session.ready && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      } else if (!session.ready) {
        setState(() => _failure = '연결에 실패했습니다. 다시 시도해 주세요.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _failure = '연결에 실패했습니다. 다시 검색해 주세요.');
      }
    } finally {
      if (mounted) setState(() => _pendingName = null);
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
      final scanning = _starting || session.scanning;
      final connecting = _pendingName != null || session.connecting;
      return BackgroundLayout(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: const SubAppBar(title: '스마트링 연결'),
          body: Stack(
            children: [
              AbsorbPointer(
                absorbing: connecting,
                child: ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    RingConnectStatusCard(
                      isScanning: scanning,
                      isConnecting: connecting,
                      discoveredCount: session.devices.length,
                      startScan: _scan,
                    ),
                    if (_failure != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: LocalText(_failure!),
                      ),
                    const SizedBox(height: 16),
                    RingConnectListCard(
                      isScanning: scanning,
                      connectList: [
                        for (final entry in rows.entries)
                          {
                            'name': _name(entry.value),
                            'address': entry.key,
                            'subtitle': identical(entry.value, saved)
                                ? '최근 연결한 기기'
                                : '${entry.value.rssi} dBm',
                          },
                      ],
                      onConnect: (key) async {
                        final device = rows[key];
                        if (device == null) return;
                        await _connect(
                          device,
                          saved: !session.devices.contains(device),
                        );
                      },
                    ),
                  ],
                ),
              ),
              if (connecting) RingConnectingOverlay(deviceName: _pendingName),
            ],
          ),
        ),
      );
    },
  );
}
