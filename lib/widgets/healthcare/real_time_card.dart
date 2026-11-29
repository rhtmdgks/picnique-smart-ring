import '../../integrations/rwfit/ring_backend.dart';
import 'package:rwfit_ble/rwfit_ble.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_data_refresh_notifier.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_live_metrics.dart';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/svg.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/ring.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_measurement_service.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_connection_service.dart';
import 'package:picnique_rosary_healthcare_smartring/util/measurement_error_message.dart';
import '../picnique_ui.dart';
import 'package:provider/provider.dart';

class RealTimeDataCard extends StatefulWidget {
  final String iconSvgPath, realTime;
  final Widget realTimeData;
  final bool isButtonExist;
  final Widget? bottomWidget;
  final DataType dataType;
  final void Function(Map<dynamic, dynamic> result)? onMeasureSuccess;

  const RealTimeDataCard({
    super.key,
    required this.iconSvgPath,
    required this.realTime,
    required this.realTimeData,
    required this.isButtonExist,
    required this.dataType,
    this.bottomWidget,
    this.onMeasureSuccess,
  });

  @override
  State<RealTimeDataCard> createState() => _RealTimeDataCardState();
}

class _RealTimeDataCardState extends State<RealTimeDataCard> {
  bool _measuring = false;
  String? _feedback;

  void _report(String message) => setState(() => _feedback = message);

  static String _notReadyMessage(Ring ring) {
    if (!ring.isConnected) {
      return '스마트링이 연결되어 있지 않아요.\n설정에서 반지 연결을 확인해 주세요.';
    }
    return '반지 연결·준비가 완료된 후 측정해 주세요.\n잠시 후 다시 시도해 주세요.';
  }

  static String _measuringMessage(DataType dataType) {
    switch (dataType) {
      case DataType.Oxygen:
        return '산소포화도 측정 중…\n약 20~40초 걸려요.\n손가락을 움직이지 마세요.';
      case DataType.HeartRate:
        return '심박수 측정 중…\n약 10~30초 걸려요.\n손가락을 움직이지 마세요.';
      case DataType.Stress:
        return Platform.isIOS
            ? '스트레스 측정 중…\n약 20~60초 걸릴 수 있어요.\n반지를 꽉 끼우고 손가락을 움직이지 마세요.'
            : '스트레스 측정 중…\n약 20~40초 걸려요.\n손가락을 움직이지 마세요.';
      default:
        return '측정 중…';
    }
  }

  String _okMessage(DataType dataType, Map<dynamic, dynamic> res) {
    switch (dataType) {
      case DataType.HeartRate:
        final hr = (res['hr'] ?? res['value'] ?? 0).toString();
        final rri = res['rri'];
        return rri != null ? '심박수 $hr bpm (RRI: $rri)' : '측정 완료';
      case DataType.Oxygen:
        final spo2 = (res['spo2'] ?? res['value'] ?? 0).toString();
        return '혈중산소 $spo2%';
      case DataType.Stress:
        final pressure = (res['pressure'] ?? res['value'] ?? 0).toString();
        return '링 추정 스트레스 점수: $pressure점';
      default:
        return '측정 완료';
    }
  }

  int? _provisional;

  Future<void> _handleMeasure(BuildContext context) async {
    if (_measuring) return;
    HapticFeedback.lightImpact();

    final ring = context.read<Ring>();
    if (!(RingBackend.rwfit?.ready ?? ring.isConnected)) {
      _report(_notReadyMessage(ring));
      return;
    }

    setState(() {
      _feedback = null;
      _measuring = true;
    });
    try {
      if (!RingBackend.isRwfit && !ring.sdkReady) {
        final ready = await RingConnectionService.ensureSdkReady(ring);
        if (!context.mounted) return;
        if (!ready) {
          _report(_notReadyMessage(ring));
          return;
        }
      }
      final Map<String, dynamic> res;
      final rwfit = RingBackend.rwfit;
      if (rwfit != null) {
        final metric = switch (widget.dataType) {
          DataType.HeartRate => RealtimeMetric.hr,
          DataType.Oxygen => RealtimeMetric.bloodOxy,
          DataType.Stress => RealtimeMetric.pressure,
          _ => throw UnsupportedError('지원하지 않는 측정입니다.'),
        };
        // The RWFit session serializes measurement and persists the final sample.
        void onSample() {
          if (!mounted) return;
          final value = rwfit.provisionalMeasurement(metric)?.value.round();
          if (value != _provisional) setState(() => _provisional = value);
        }

        rwfit.addListener(onSample);
        try {
          await rwfit.measure(metric);
        } finally {
          rwfit.removeListener(onSample);
        }
        final value = rwfit.latestMeasurement?.value;
        if (value == null || !value.isFinite || value <= 0) {
          throw StateError('유효한 측정값을 받지 못했습니다.');
        }
        res = {'value': value.round()};
        if (context.mounted) {
          context.read<HealthLiveMetrics>().record(
            widget.dataType,
            value.round(),
          );
          context.read<HealthDataRefreshNotifier>().notifyChanged(
            widget.dataType,
          );
        }
      } else {
        res = await RingMeasurementService.measureManual(widget.dataType);
      }

      if (!context.mounted) return;
      widget.onMeasureSuccess?.call(res);
      _report(_okMessage(widget.dataType, res));
    } on PlatformException catch (e) {
      if (context.mounted) {
        _report(measurementErrorMessage(e, dataType: widget.dataType));
      }
    } catch (e) {
      if (context.mounted) _report('측정 중 문제가 발생했어요.\n잠시 후 다시 시도해 주세요.');
    } finally {
      if (mounted)
        setState(() {
          _measuring = false;
          _provisional = null;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final heart = widget.dataType == DataType.HeartRate;
    final supporting = detailStyle.copyWith(color: secondaryInk);
    return PicPanel(
      color: panelColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (heart)
                const PicIcon(
                  sh.LucideIcons.heartPulse,
                  color: accentColor,
                  size: 22,
                )
              else
                SvgPicture.asset(
                  widget.iconSvgPath,
                  width: opticalSize(context, 22),
                  height: opticalSize(context, 22),
                  excludeFromSemantics: true,
                  colorFilter: const ColorFilter.mode(
                    accentColor,
                    BlendMode.srcIn,
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: LocalText(
                  widget.isButtonExist ? '최근 측정' : '측정 데이터',
                  style: rowStyle.copyWith(color: inkColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Semantics(liveRegion: true, child: widget.realTimeData),
          if (widget.realTime.isNotEmpty) ...[
            const SizedBox(height: 6),
            LocalText(widget.realTime, style: supporting),
          ],
          if (widget.bottomWidget != null) widget.bottomWidget!,
          if (widget.isButtonExist) ...[
            const SizedBox(height: 16),
            if (_provisional case final value?)
              Semantics(
                liveRegion: true,
                child: Text(
                  '${picniqueTr(context, '측정 중…')}  $value ${switch (widget.dataType) {
                    DataType.HeartRate => 'bpm',
                    DataType.Oxygen => '%',
                    _ => picniqueTr(context, '점'),
                  }}',
                  key: const ValueKey('manual-provisional-reading'),
                  style: supporting,
                ),
              ),
            if (_feedback != null || _measuring)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(
                  liveRegion: true,
                  child: LocalText(
                    _measuring
                        ? _measuringMessage(widget.dataType)
                        : _feedback!,
                    style: supporting,
                  ),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: heart
                  ? _HeartMeasureAction(
                      onPressed: _measuring
                          ? null
                          : () => _handleMeasure(context),
                    )
                  : PicAction(
                      widget.dataType == DataType.Rosary ? '봉헌하기' : '측정하기',
                      primary: true,
                      onPressed: _measuring
                          ? null
                          : () => _handleMeasure(context),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeartMeasureAction extends StatelessWidget {
  const _HeartMeasureAction({required this.onPressed});
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minWidth: 112, minHeight: 52),
    child: sh.Button(
      key: const ValueKey('heart-measure-button'),
      style: const sh.ButtonStyle.primary(),
      alignment: Alignment.center,
      disableTransition: MediaQuery.disableAnimationsOf(context),
      onPressed: onPressed,
      child: Row(
        key: const ValueKey('heart-measure-group'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const PicIcon(sh.LucideIcons.activity, size: 18, color: plumInk),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              picniqueTr(context, '측정하기'),
              key: const ValueKey('heart-measure-label'),
              textAlign: TextAlign.center,
              style: rowStyle.copyWith(
                color: plumInk,
                fontSize: 16,
                height: 1.2,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
