import '../../integrations/rwfit/ring_backend.dart';
import '../../integrations/rwfit/rwfit_session.dart';
import 'package:rwfit_ble/rwfit_ble.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_data_refresh_notifier.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_live_metrics.dart';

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
import 'active_measurement_panel.dart';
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
  String? _waitingStatus;
  final _cancelled = ValueNotifier(false);
  String? _feedback;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.isCurrentOf(context) == false && _waitingStatus != null) {
      _cancelled.value = true;
    }
  }

  @override
  void dispose() {
    _cancelled.value = true;
    _cancelled.dispose();
    super.dispose();
  }

  void _report(String message) => setState(() => _feedback = message);

  static String _notReadyMessage(Ring ring) {
    if (!ring.isConnected) {
      return '스마트링이 연결되어 있지 않아요.\n설정에서 반지 연결을 확인해 주세요.';
    }
    return '반지 연결·준비가 완료된 후 측정해 주세요.\n잠시 후 다시 시도해 주세요.';
  }

  static String _waitLabel(RwfitSession session) {
    if (session.measurementIsWaitingOnHistory) return '동기화 대기 중';
    return session.recoveryInProgress ? '재연결 중' : '측정 준비 중';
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
    final rwfit = RingBackend.rwfit;
    if (rwfit == null && !ring.isConnected) {
      _report(_notReadyMessage(ring));
      return;
    }

    _cancelled.value = false;
    setState(() {
      _feedback = null;
      _measuring = true;
      _waitingStatus = rwfit == null ? null : _waitLabel(rwfit);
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
      if (rwfit != null) {
        final metric = switch (widget.dataType) {
          DataType.HeartRate => RealtimeMetric.hr,
          DataType.Oxygen => RealtimeMetric.bloodOxy,
          DataType.Stress => RealtimeMetric.pressure,
          _ => throw UnsupportedError('지원하지 않는 측정입니다.'),
        };
        // The RWFit session serializes measurement and persists the final sample.
        void onSessionChange() {
          if (!mounted) return;
          if (_waitingStatus != null) {
            final status = _waitLabel(rwfit);
            if (_waitingStatus != status)
              setState(() => _waitingStatus = status);
          } else {
            final value = rwfit.provisionalMeasurement(metric)?.value.round();
            if (value != _provisional) setState(() => _provisional = value);
          }
        }

        rwfit.addListener(onSessionChange);
        final RealtimeData? reading;
        try {
          onSessionChange();
          reading = await rwfit.requestMeasurement(
            metric,
            cancelled: _cancelled,
            isVisible: () =>
                mounted && ModalRoute.of(context)?.isCurrent != false,
            onAccepted: () {
              if (mounted) {
                setState(() {
                  _waitingStatus = null;
                  _provisional = rwfit
                      .provisionalMeasurement(metric)
                      ?.value
                      .round();
                });
              }
            },
          );
        } finally {
          rwfit.removeListener(onSessionChange);
        }
        if (reading == null) return;
        final value = reading.value;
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
    } on RwfitMeasurementUnavailable catch (e) {
      if (context.mounted) {
        _report(switch (e.reason) {
          RwfitMeasurementBlock.busy => '다른 스마트링 작업이 끝난 뒤 다시 측정해 주세요.',
          RwfitMeasurementBlock.disconnected =>
            '스마트링이 연결되어 있지 않아요.\n설정에서 반지 연결을 확인해 주세요.',
          RwfitMeasurementBlock.notReady =>
            '반지 연결·준비가 완료된 후 측정해 주세요.\n잠시 후 다시 시도해 주세요.',
          RwfitMeasurementBlock.syncPending =>
            '동기화가 아직 진행 중이에요. 완료 후 다시 측정해 주세요.',
          RwfitMeasurementBlock.syncFailed => '스마트링 기록을 가져오지 못했습니다.',
        });
      }
    } on PlatformException catch (e) {
      if (context.mounted) {
        _report(measurementErrorMessage(e, dataType: widget.dataType));
      }
    } catch (e) {
      if (context.mounted) _report('측정 중 문제가 발생했어요.\n잠시 후 다시 시도해 주세요.');
    } finally {
      if (mounted) {
        setState(() {
          _measuring = false;
          _waitingStatus = null;
          _provisional = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_measuring) {
      return ActiveMeasurementPanel(
        key: ValueKey(switch (_waitingStatus) {
          null => 'manual-measurement-active',
          '동기화 대기 중' => 'manual-measurement-waiting-for-sync',
          _ => 'manual-measurement-preparing',
        }),
        metric: widget.dataType,
        receivedValue: _provisional,
        waitingStatus: _waitingStatus,
      );
    }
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
            if (_feedback case final feedback?)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(
                  liveRegion: true,
                  child: LocalText(feedback, style: supporting),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: heart
                  ? _HeartMeasureAction(
                      onPressed: () => _handleMeasure(context),
                    )
                  : PicAction(
                      widget.dataType == DataType.Rosary ? '봉헌하기' : '측정하기',
                      primary: true,
                      onPressed: () => _handleMeasure(context),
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
