import '../picnique_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/util/TrendUtil.dart';

class StressHrvMessageResult {
  const StressHrvMessageResult({required this.isNight, required this.message});

  final bool isNight;
  final String message;

  String get label => isNight ? '야간 HRV' : 'HRV';
}

class StressHrvMessages extends StatelessWidget {
  const StressHrvMessages({super.key, required this.future});

  final Future<StressHrvMessageResult> future;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<StressHrvMessageResult>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          final label = isNightHrvPeriod() ? '야간 HRV' : 'HRV';
          return _StressMessageTile(label: label, message: '메시지를 불러오고 있어요...');
        }
        if (snapshot.hasError || snapshot.data == null) {
          final label = isNightHrvPeriod() ? '야간 HRV' : 'HRV';
          return _StressMessageTile(
            label: label,
            message: '메시지를 불러오지 못했어요.\n잠시 후 다시 확인해 주세요.',
          );
        }

        final result = snapshot.data!;
        return _StressMessageTile(label: result.label, message: result.message);
      },
    );
  }
}

Future<StressHrvMessageResult> buildStressHrvMessages() async {
  final isNight = isNightHrvPeriod();

  if (isNight) {
    final message =
        await getNightHrvMessage() ?? '어젯밤 회복 데이터가 아직 없어요.\n수면 후 다시 확인보면 좋아요.';
    return StressHrvMessageResult(isNight: true, message: message);
  }

  final message =
      await getHrvTrendMessage() ??
      '지난 2주 평균과 비교할 HRV 데이터가 아직 없어요.\n조금 더 모이면 알려드릴게요.';
  return StressHrvMessageResult(isNight: false, message: message);
}

class _StressMessageTile extends StatelessWidget {
  const _StressMessageTile({required this.label, required this.message});

  final String label;
  final String message;

  @override
  Widget build(BuildContext context) {
    return PicPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LocalText(
            label,
            style: titleStyle.copyWith(color: accentColor, fontSize: 18),
          ),
          const SizedBox(height: 6),
          LocalText(message, style: detailStyle),
        ],
      ),
    );
  }
}
