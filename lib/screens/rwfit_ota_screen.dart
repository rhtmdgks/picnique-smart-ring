import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import '../integrations/rwfit/rwfit_ota.dart';
import '../l10n/picnique_locale.dart';
import '../widgets/picnique_ui.dart';

class RwfitOtaScreen extends StatefulWidget {
  const RwfitOtaScreen({
    super.key,
    required this.ota,
    required this.linkChanges,
  });
  final RwfitOta ota;
  final Listenable linkChanges;
  @override
  State<RwfitOtaScreen> createState() => _RwfitOtaScreenState();
}

class _RwfitOtaScreenState extends State<RwfitOtaScreen> {
  bool confirm = false;
  @override
  Widget build(BuildContext context) {
    final ota = widget.ota;
    return ListenableBuilder(
      listenable: Listenable.merge([ota, widget.linkChanges]),
      builder: (context, _) {
        final connected = ota.port.link != null;
        final canInstall =
            ota.phase == OtaPhase.available &&
            ota.fresh &&
            !ota.active &&
            !ota.recoveryOnly;
        final admission = confirm && canInstall;
        final transferring =
            ota.phase == OtaPhase.transferring ||
            ota.phase == OtaPhase.downloading;
        final status = switch (ota.phase) {
          OtaPhase.checking => '공식 펌웨어를 확인하고 있어요.',
          OtaPhase.downloading => '공식 펌웨어를 내려받고 확인하고 있어요.',
          OtaPhase.transferring => '반지에 펌웨어를 전송하고 있어요.',
          OtaPhase.verifying => '반지가 다시 연결되면 설치된 버전을 확인해요.',
          OtaPhase.uncertain =>
            '설치 결과를 확인하지 못했어요. 반지를 다시 연결한 후 버전을 확인해 주세요. 다시 설치하지 마세요.',
          OtaPhase.busy => '다른 반지 작업이 끝나면 다시 시도해 주세요.',
          OtaPhase.rejected => '설치가 거부되었어요. 반지 상태와 업데이트 모듈을 확인해 주세요.',
          _ when !connected => '반지를 연결한 뒤 다시 확인해 주세요.',
          _ when !ota.fresh && ota.checkedLink != null =>
            '반지 연결이 변경되었습니다. 다시 확인해 주세요.',
          OtaPhase.available => '설치할 새 버전이 있어요.',
          OtaPhase.current => '이 반지에 설치할 더 최신의 공식 업데이트가 없어요.',
          OtaPhase.installed => '새 펌웨어 버전을 확인했어요.',
          OtaPhase.lowBattery => '업데이트하려면 반지 배터리가 50% 이상이어야 해요.',
          OtaPhase.unavailable => '이 앱에는 이 기기에 필요한 업데이트 모듈이 없어요.',
          OtaPhase.error => '업데이트를 확인하지 못했어요. 연결과 공식 펌웨어 정보를 확인해 주세요.',
          _ => '연결된 반지의 버전과 업데이트 가능 여부를 확인해 주세요.',
        };
        return PicPage(
          header: const PicHeading('반지 업데이트'),
          body: ListView(
            padding: pageInsets,
            children: [
              PicPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        PicIcon(sh.LucideIcons.cpu),
                        SizedBox(width: 10),
                        Expanded(
                          child: LocalText('반지 소프트웨어', style: titleStyle),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Semantics(
                      liveRegion: true,
                      child: LocalText(
                        status,
                        style: bodyStyle,
                        key: const Key('ota-status'),
                      ),
                    ),
                    if (ota.active) ...[
                      const SizedBox(height: 14),
                      if (transferring && ota.fraction != null)
                        _Progress(ota.fraction!)
                      else
                        const PicBusy(),
                    ],
                    if (ota.fresh && ota.current != null) ...[
                      const SizedBox(height: 16),
                      _Version('현재 펌웨어', ota.current!.deviceNo),
                      if (ota.candidate != null)
                        _Version('설치할 버전', ota.candidate!.version),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (admission) ...[
                const LocalText('설치 전 확인', style: titleStyle),
                const SizedBox(height: 8),
                const LocalText(
                  '설치를 시작한 후에는 취소할 수 없어요. 앱을 열어 두고 반지를 휴대폰 가까이에 두세요.',
                  style: bodyStyle,
                ),
                const SizedBox(height: 12),
                PicAction(
                  '업데이트 설치',
                  primary: true,
                  key: const Key('ota-confirm'),
                  onPressed: () {
                    setState(() => confirm = false);
                    ota.install();
                  },
                ),
                PicAction(
                  '취소',
                  quiet: true,
                  onPressed: () => setState(() => confirm = false),
                ),
              ] else if (ota.recoveryOnly && !ota.active) ...[
                const LocalText(
                  '설치 결과가 확인되기 전에는 반지의 다른 기능을 사용할 수 없어요. 버전 확인이 계속 실패하면 고객지원에 문의해 주세요.',
                  style: detailStyle,
                ),
                const SizedBox(height: 12),
                PicAction(
                  '설치된 버전 확인',
                  primary: true,
                  onPressed: ota.verifyPending,
                ),
              ] else if (!ota.active) ...[
                if (ota.phase == OtaPhase.idle) ...[
                  const LocalText(
                    '제조사 서버에는 반지 모델명만 보내요. 건강 기록은 보내지 않아요.',
                    style: detailStyle,
                  ),
                  const SizedBox(height: 12),
                ],
                if (canInstall)
                  PicAction(
                    '업데이트 설치',
                    primary: true,
                    key: const Key('ota-install'),
                    onPressed: () => setState(() => confirm = true),
                  ),
                PicAction(
                  '공식 업데이트 확인',
                  primary: !canInstall,
                  onPressed: connected
                      ? () {
                          setState(() => confirm = false);
                          ota.check();
                        }
                      : null,
                ),
                if (!connected)
                  PicAction(
                    '반지 연결 설정',
                    onPressed: () => Navigator.of(
                      context,
                    ).pushNamed('/connect-ring-setting'),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Version extends StatelessWidget {
  const _Version(this.label, this.version);
  final String label, version;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    children: [
      LocalText(label, style: detailStyle),
      Text(version, style: bodyStyle),
    ],
  );
}

class _Progress extends StatelessWidget {
  const _Progress(this.value);
  final double value;
  @override
  Widget build(BuildContext context) {
    final percent = '${(100 * value).floor()}%';
    return Semantics(
      value: percent,
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: Container(
                height: 8,
                alignment: Alignment.centerLeft,
                color: borderColor,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: value),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  builder: (_, v, child) =>
                      FractionallySizedBox(widthFactor: v, child: child),
                  child: const ColoredBox(
                    color: accentColor,
                    child: SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          ExcludeSemantics(child: Text(percent, style: detailStyle)),
        ],
      ),
    );
  }
}
