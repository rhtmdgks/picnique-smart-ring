import '../picnique_ui.dart';
import 'ring_figure.dart';
import '../../integrations/rwfit/ring_backend.dart';
import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:flutter/services.dart';
import 'dart:io' show Platform;
import 'package:picnique_rosary_healthcare_smartring/providers/ring.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/setting/barrery_status.dart';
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
        final isReconnecting =
            ringProvider.isReconnecting &&
            !isConnected &&
            ringProvider.hasSavedDevice;
        final showPaired = isConnected || isReconnecting;

        String title;
        if (isConnected) {
          title = ringProvider.name ?? '연결된 스마트링';
        } else if (isReconnecting) {
          title = '${ringProvider.savedName ?? '스마트링'} (재연결 중…)';
        } else {
          title = '연결된 스마트링 없음';
        }

        final displayAddress = isConnected
            ? (ringProvider.address ?? '')
            : (ringProvider.savedAddress ?? '');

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
                        fontWeight: FontWeight.w600,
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
                    letterSpacing: -.5,
                  ),
                ),
              ),
              if (showPaired) ...[
                const SizedBox(height: 8),
                Text(
                  _formatAddress(displayAddress),
                  style: detailStyle.copyWith(color: mutedPlum),
                ),
                if (isConnected)
                  BatteryStatus(
                    darkInk: true,
                    battery: ringProvider.battery,
                    isCharging: ringProvider.isCharging,
                  )
                else
                  LocalText(
                    '자동 재연결 대기',
                    style: detailStyle.copyWith(color: mutedPlum),
                  ),
              ],
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerLeft,
                child: PicAction(
                  showPaired ? '연결 끊기' : '연결하기',
                  primary: false,
                  onPressed: showPaired
                      ? () => _disconnect(context, ringProvider)
                      : () => Navigator.pushNamed(
                          context,
                          '/connect-ring-setting',
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
