import 'dart:async';

enum FirmwareCheckState {
  unsupported,
  notConnected,
  alreadyChecking,
  connectionChanged,
  readFailed,
  versionUnavailable,
  releaseUnverified,
}

class FirmwareVersionReport {
  const FirmwareVersionReport({this.hardware, this.firmware});

  final String? hardware;
  final String? firmware;
}

class FirmwareCheckResult {
  const FirmwareCheckResult(
    this.state, {
    this.session,
    this.hardware,
    this.firmware,
  });

  final FirmwareCheckState state;
  final Object? session;
  final String? hardware;
  final String? firmware;
}

/// Read-only preflight. A device-reported version is not a package approval.
/// No release source, download, installer, or automatic retry is enabled here.
class FirmwareUpdateCheck {
  FirmwareUpdateCheck({
    required this.supported,
    required Object? Function() currentSession,
    required Future<FirmwareVersionReport> Function() readVersions,
    Duration timeout = const Duration(seconds: 15),
  }) : _currentSession = currentSession,
       _readVersions = readVersions,
       _timeout = timeout;

  final bool supported;
  final Object? Function() _currentSession;
  final Future<FirmwareVersionReport> Function() _readVersions;
  final Duration _timeout;
  bool _readInFlight = false;

  Future<FirmwareCheckResult> check() async {
    if (!supported) {
      return const FirmwareCheckResult(FirmwareCheckState.unsupported);
    }
    final session = _currentSession();
    if (session == null) {
      return const FirmwareCheckResult(FirmwareCheckState.notConnected);
    }
    if (_readInFlight) {
      return FirmwareCheckResult(
        FirmwareCheckState.alreadyChecking,
        session: session,
      );
    }

    _readInFlight = true;
    try {
      // Timeout limits the UI wait, not the native read. The underlying
      // operation retains the single-flight lock until it actually settles.
      final report = await Future<FirmwareVersionReport>.sync(
        _readVersions,
      ).whenComplete(() => _readInFlight = false).timeout(_timeout);
      if (!identical(session, _currentSession())) {
        return const FirmwareCheckResult(FirmwareCheckState.connectionChanged);
      }
      final hardware = _displayVersion(report.hardware);
      final firmware = _displayVersion(report.firmware);
      return FirmwareCheckResult(
        hardware == null || firmware == null
            ? FirmwareCheckState.versionUnavailable
            : FirmwareCheckState.releaseUnverified,
        session: session,
        hardware: hardware,
        firmware: firmware,
      );
    } catch (_) {
      return identical(session, _currentSession())
          ? FirmwareCheckResult(FirmwareCheckState.readFailed, session: session)
          : const FirmwareCheckResult(FirmwareCheckState.connectionChanged);
    }
  }

  static String? _displayVersion(String? value) {
    if (value == null) return null;
    // Device values are display-only. Reject controls, oversized values, and
    // placeholders; do not infer model identity or semantic version ordering.
    final version = value.replaceFirst(RegExp(r'\x00+$'), '').trim();
    if (version.isEmpty ||
        version.length > 48 ||
        !RegExp(r'^[A-Za-z0-9][A-Za-z0-9 ._+\-]*$').hasMatch(version)) {
      return null;
    }
    if (const {'unknown', 'n/a', 'null'}.contains(version.toLowerCase())) {
      return null;
    }
    return version;
  }
}
