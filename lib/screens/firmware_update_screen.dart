import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';

import '../ring/firmware_update_check.dart';
import '../ring/repository/ring_repository.dart';
import '../widgets/sub_app_bar.dart';
import 'layouts/background_layout.dart';

class FirmwareUpdateScreen extends StatefulWidget {
  const FirmwareUpdateScreen({
    super.key,
    required this.checker,
    required this.session,
    required this.backendLabel,
  });

  static const routeName = '/firmware-update-setting';

  static final _repo = RingRepository.instance;
  static final _iosQring = FirmwareUpdateCheck(
    supported: true,
    currentSession: () =>
        _repo.isConnected ? _repo.deviceInfoSession.value : null,
    readVersions: () async {
      final info = await _repo.deviceInfo.read();
      return FirmwareVersionReport(
        hardware: info.hwVersion,
        firmware: info.fwVersion,
      );
    },
  );
  static final _unsupported = FirmwareUpdateCheck(
    supported: false,
    currentSession: () => null,
    readVersions: () => throw UnsupportedError('Platform/backend'),
  );

  static FirmwareUpdateScreen forBackend({
    required bool isRwfit,
    required bool isIOS,
  }) {
    final enabled = !isRwfit && isIOS;
    return FirmwareUpdateScreen(
      checker: enabled ? _iosQring : _unsupported,
      session: enabled ? _repo.deviceInfoSession : const _NoSession(),
      backendLabel: isRwfit ? 'RWFit' : (isIOS ? 'iOS QRing' : 'QRing'),
    );
  }

  final FirmwareUpdateCheck checker;
  final ValueListenable<Object?> session;
  final String backendLabel;

  @override
  State<FirmwareUpdateScreen> createState() => _FirmwareUpdateScreenState();
}

class _FirmwareUpdateScreenState extends State<FirmwareUpdateScreen> {
  FirmwareCheckResult? _result;
  bool _checking = false;

  Future<void> _check() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _result = null;
    });
    final result = await widget.checker.check();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _result = result;
    });
  }

  @override
  Widget build(BuildContext context) => BackgroundLayout(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const SubAppBar(title: '펌웨어 업데이트'),
      body: ValueListenableBuilder<Object?>(
        valueListenable: widget.session,
        builder: (context, session, _) {
          final result = _result;
          final stale =
              result?.session != null && !identical(result!.session, session);
          final state = stale
              ? FirmwareCheckState.connectionChanged
              : result?.state;
          final canCheck = widget.checker.supported;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              LocalText(widget.backendLabel),
              const SizedBox(height: 12),
              LocalText(
                _checking
                    ? '연결된 반지의 버전을 확인하는 중입니다.'
                    : _status(canCheck, session, state),
                key: const Key('firmware-check-status'),
              ),
              if (_checking) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(semanticsLabel: picniqueTr(context, '반지 버전 확인 중')),
              ],
              if (!stale && result?.firmware != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const LocalText('현재 펌웨어'),
                  subtitle: LocalText(result!.firmware!),
                ),
              if (!stale && result?.hardware != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const LocalText('하드웨어 리비전'),
                  subtitle: LocalText(result!.hardware!),
                ),
              const SizedBox(height: 16),
              if (canCheck)
                OutlinedButton(
                  onPressed: _checking || session == null ? null : _check,
                  child: const LocalText('업데이트 가능 여부 확인'),
                ),
              const FilledButton(onPressed: null, child: LocalText('업데이트 설치')),
              if (canCheck && session == null)
                TextButton(
                  onPressed: () =>
                      Navigator.of(context).pushNamed('/connect-ring-setting'),
                  child: const LocalText('반지 연결 설정'),
                ),
            ],
          );
        },
      ),
    ),
  );

  String _status(bool supported, Object? session, FirmwareCheckState? state) {
    if (!supported) return '이 환경에서는 펌웨어 업데이트를 지원하지 않습니다.';
    return switch (state) {
      FirmwareCheckState.unsupported => '이 환경에서는 펌웨어 업데이트를 지원하지 않습니다.',
      FirmwareCheckState.notConnected => '반지를 연결한 뒤 다시 확인해 주세요.',
      FirmwareCheckState.alreadyChecking => '이전 버전 확인을 마칠 때까지 기다려 주세요.',
      FirmwareCheckState.connectionChanged => '반지 연결이 변경되었습니다. 다시 확인해 주세요.',
      FirmwareCheckState.readFailed => '반지 버전을 읽지 못했습니다. 연결을 확인한 뒤 다시 시도해 주세요.',
      FirmwareCheckState.versionUnavailable =>
        '반지가 필요한 버전 정보를 제공하지 않아 설치할 수 없습니다.',
      FirmwareCheckState.releaseUnverified =>
        '이 반지에 맞는 제조사 공식 업데이트를 확인하지 못해 설치할 수 없습니다.',
      null =>
        session == null
            ? '반지를 연결한 뒤 버전을 확인할 수 있습니다.'
            : '연결된 반지의 버전과 업데이트 가능 여부를 확인해 주세요.',
    };
  }
}

class _NoSession implements ValueListenable<Object?> {
  const _NoSession();
  @override
  Object? get value => null;
  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}
}
