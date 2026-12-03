import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:intl/intl.dart';
import '../picnique_ui.dart';
import 'ring_figure.dart';
import '../../integrations/rwfit/ring_backend.dart';
import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:flutter/services.dart';
import 'dart:io' show Platform;
import 'package:picnique_rosary_healthcare_smartring/providers/ring.dart';
import 'package:provider/provider.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_background_keepalive.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_connection_coordinator.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_live_activity.dart';
import 'package:picnique_rosary_healthcare_smartring/util/BLERealtimeLogger.dart';

class RingStatusCard extends StatelessWidget {
  const RingStatusCard({super.key});

  static const int _maxAddressLength = 16;

  static String _formatAddress(String address) {
    if (address.length <= _maxAddressLength) return address;
    return '${address.substring(0, _maxAddressLength)}...';
  }

  static const MethodChannel _bleChannel = MethodChannel(
    'com.example.picnique_ring/ble',
  );
  static const MethodChannel _fgChannel = MethodChannel(
    'com.example.picnique_ring/foreground_service_channel',
  );

  Future<void> _disconnect(BuildContext context, Ring ringProvider) async {
    if (RingBackend.isRwfit) {
      try {
        await RingBackend.rwfit!.disconnect();
      } catch (e) {
        if (context.mounted) picMessage(context, '연결 해제 실패: $e');
      }
      return;
    }
    final liveActivity = context.read<RingLiveActivity>();
    String? deviceAddress(BluetoothDevice d) {
      try {
        // ignore: deprecated_member_use
        return d.remoteId.str;
      } catch (_) {
        try {
          // ignore: deprecated_member_use
          return d.id.toString();
        } catch (_) {
          return null;
        }
      }
    }

    try {
      await RingConnectionCoordinator.instance.onManualDisconnect();

      if (Platform.isAndroid) {
        await FlutterBluePlus.stopScan();
        final targetAddr = ringProvider.address ?? ringProvider.savedAddress;
        if (targetAddr != null && targetAddr.isNotEmpty) {
          final connected = FlutterBluePlus.connectedDevices;
          for (final d in connected) {
            final id = deviceAddress(d);
            if (id == targetAddr) {
              try {
                await d.disconnect();
              } catch (_) {}
              break;
            }
          }
        }
      }

      final ok = await _bleChannel.invokeMethod<bool>('disconnect');
      if (ok != true) {
        debugPrint('Native disconnect returned: $ok');
      }

      try {
        await _fgChannel.invokeMethod('stopService');
      } catch (_) {}
      await RingBackgroundKeepalive.stop();
      try {
        await liveActivity.stop();
      } catch (_) {}
      try {
        await BleRealtimeLogger.stop();
      } catch (_) {}

      ringProvider.resetRing();
      await ringProvider.clearPersist();

      if (!context.mounted) return;
      picMessage(context, '스마트링 연결을 끊었습니다.');
    } on PlatformException catch (e) {
      if (!context.mounted) return;
      picMessage(context, '연결 해제 실패: ${e.code} ${e.message ?? ''}');
    } catch (e) {
      if (!context.mounted) return;
      picMessage(context, '연결 해제 중 오류가 발생했습니다: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<Ring>(
      builder: (context, ringProvider, child) {
        final isConnected =
            ringProvider.isConnected &&
            (ringProvider.address?.isNotEmpty ?? false);
        if (isConnected) {
          final rwfit = RingBackend.rwfit;
          return _ConnectedRingCard(
            status: rwfit == null || rwfit.ready
                ? '연결됨'
                : rwfit.waitingForSavedRingReady
                ? '블루투스 연결됨 · 측정 준비 중'
                : '연결 확인',
            name: ringProvider.name,
            address: _formatAddress(ringProvider.address!),
            battery: ringProvider.battery,
            charging: ringProvider.isCharging,
            onDisconnect: () => _disconnect(context, ringProvider),
          );
        }
        final isReconnecting =
            ringProvider.isReconnecting && ringProvider.hasSavedDevice;
        if (!isReconnecting) {
          return _DisconnectedRingCard(
            onConnect: () =>
                Navigator.pushNamed(context, '/connect-ring-setting'),
          );
        }

        final title = '${ringProvider.savedName ?? '스마트링'} (재연결 중…)';
        final displayAddress = ringProvider.savedAddress ?? '';

        return PicPanel(
          color: porcelain,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: LocalText(
                      '스마트링',
                      style: detailStyle.copyWith(
                        color: mutedPlum,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const RingFigure(width: 92),
                ],
              ),
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: LocalText(
                  title,
                  style: titleStyle.copyWith(
                    fontSize: 24,
                    color: plumInk,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -.5,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _formatAddress(displayAddress),
                style: detailStyle.copyWith(
                  color: mutedPlum,
                  fontWeight: FontWeight.w400,
                ),
              ),
              LocalText(
                '자동 재연결 대기',
                style: detailStyle.copyWith(
                  color: mutedPlum,
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerLeft,
                child: _RingConnectionAction(
                  connected: true,
                  onPressed: () => _disconnect(context, ringProvider),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DisconnectedRingCard extends StatelessWidget {
  const _DisconnectedRingCard({required this.onConnect});

  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final label = LocalText(
      '스마트링',
      key: const ValueKey('disconnected-ring-label'),
      style: detailStyle.copyWith(
        color: mutedPlum,
        fontWeight: FontWeight.w500,
      ),
    );
    final statusStyle = titleStyle.copyWith(
      color: plumInk,
      fontSize: 21,
      letterSpacing: -.35,
      fontWeight: FontWeight.w600,
    );
    Widget status({bool wrapKoreanAtWord = false}) => Semantics(
      liveRegion: true,
      child: wrapKoreanAtWord
          ? Text(
              '연결된\n스마트링 없음',
              key: const ValueKey('disconnected-ring-status'),
              semanticsLabel: '연결된 스마트링 없음',
              style: statusStyle,
            )
          : LocalText(
              '연결된 스마트링 없음',
              key: const ValueKey('disconnected-ring-status'),
              style: statusStyle,
            ),
    );
    return PicPanel(
      key: const ValueKey('disconnected-ring-card'),
      color: porcelain,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final large = MediaQuery.textScalerOf(context).scale(16) >= 23;
              if (large || box.maxWidth < 238) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: label),
                        const SizedBox(width: 8),
                        const RingFigure(
                          key: ValueKey('disconnected-ring-art'),
                          width: 62,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    status(
                      wrapKoreanAtWord:
                          large &&
                          Localizations.localeOf(context).languageCode == 'ko',
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [label, const SizedBox(height: 4), status()],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const RingFigure(
                    key: ValueKey('disconnected-ring-art'),
                    width: 92,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          _RingConnectionAction(connected: false, onPressed: onConnect),
        ],
      ),
    );
  }
}

/// Connected settings use both columns for live device information. The
/// disconnected view keeps its existing artwork and pairing control.
class _ConnectedRingCard extends StatelessWidget {
  const _ConnectedRingCard({
    required this.name,
    required this.address,
    required this.battery,
    required this.charging,
    required this.onDisconnect,
    required this.status,
  });

  final String status;
  final String? name;
  final String address;
  final int? battery;
  final bool charging;
  final VoidCallback onDisconnect;

  @override
  Widget build(BuildContext context) {
    final labelStyle = detailStyle.copyWith(
      color: mutedPlum,
      fontWeight: FontWeight.w500,
    );
    final identity = Column(
      key: const ValueKey('connected-ring-identity'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LocalText('스마트링', style: labelStyle),
        const SizedBox(height: 5),
        Semantics(
          header: true,
          child: Text(
            name?.trim().isNotEmpty == true
                ? name!
                : picniqueTr(context, '스마트링'),
            style: titleStyle.copyWith(
              fontSize: 23,
              color: plumInk,
              fontWeight: FontWeight.w600,
              letterSpacing: -.45,
            ),
          ),
        ),
        const SizedBox(height: 7),
        Semantics(
          liveRegion: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: PicIcon(
                  status == '연결됨'
                      ? sh.LucideIcons.circleCheck
                      : sh.LucideIcons.clock,
                  size: 15,
                  color: plum,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(child: LocalText(status, style: labelStyle)),
            ],
          ),
        ),
        if (address.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            address,
            style: detailStyle.copyWith(
              color: mutedPlum,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ],
    );

    final batteryValue = battery == null
        ? null
        : NumberFormat.percentPattern(
            Localizations.localeOf(context).toLanguageTag(),
          ).format(battery! / 100);
    final deviceBattery = DecoratedBox(
      key: const ValueKey('connected-ring-battery'),
      decoration: BoxDecoration(
        color: const Color(0xffe1d7ea),
        border: Border.all(color: const Color(0xffd1c1de)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 5,
              children: [
                PicIcon(
                  charging
                      ? sh.LucideIcons.batteryCharging
                      : switch (battery ?? 0) {
                          >= 75 => sh.LucideIcons.batteryFull,
                          >= 40 => sh.LucideIcons.batteryMedium,
                          > 0 => sh.LucideIcons.batteryLow,
                          _ => sh.LucideIcons.battery,
                        },
                  color: plum,
                  size: 16,
                ),
                LocalText('배터리', style: labelStyle),
              ],
            ),
            const SizedBox(height: 3),
            if (batteryValue != null)
              Text(
                batteryValue,
                key: const ValueKey('connected-ring-battery-value'),
                style: titleStyle.copyWith(
                  fontSize: 26,
                  color: plumInk,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -.65,
                ),
              )
            else
              LocalText('데이터 없음', style: labelStyle),
            if (charging) LocalText('충전 중', style: labelStyle),
          ],
        ),
      ),
    );

    return PicPanel(
      color: porcelain,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final large = MediaQuery.textScalerOf(context).scale(16) >= 23;
              if (large || box.maxWidth < 238) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    identity,
                    const SizedBox(height: 12),
                    deviceBattery,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: identity),
                  const SizedBox(width: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 100,
                      maxWidth: 112,
                    ),
                    child: deviceBattery,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 15),
          _RingConnectionAction(connected: true, onPressed: onDisconnect),
        ],
      ),
    );
  }
}

class _RingConnectionAction extends StatelessWidget {
  const _RingConnectionAction({
    required this.connected,
    required this.onPressed,
  });

  final bool connected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 52, minWidth: 112),
    child: sh.Button(
      key: const ValueKey('ring-connection-action'),
      style: const sh.ButtonStyle.secondary(),
      alignment: Alignment.center,
      onPressed: onPressed,
      disableTransition: MediaQuery.disableAnimationsOf(context),
      child: Row(
        key: const ValueKey('ring-connection-action-content'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          PicIcon(
            connected ? sh.LucideIcons.unlink : sh.LucideIcons.bluetooth,
            key: const ValueKey('ring-connection-action-icon'),
            size: 18,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              picniqueTr(context, connected ? '연결 끊기' : '연결하기'),
              key: const ValueKey('ring-connection-action-label'),
              textAlign: TextAlign.center,
              style: bodyStyle.copyWith(
                fontSize: 16,
                height: 1.2,
                fontWeight: FontWeight.w600,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
