part of 'rwfit_session.dart';

/// The only production port allowed to start a transfer. Never uses display
/// names as identities. The SDK capability event has to match this target.
class _SessionOtaPort implements OtaPort {
  _SessionOtaPort(this.s);
  final RwfitSession s;
  @override
  bool get foreground => !s._disposed && s._appForeground;
  @override
  OtaLink? get link {
    final d = s.device;
    if (d == null || !s.ready || s._disposed) return null;
    final id = s.identity(d).trim().toLowerCase();
    return id.isEmpty ? null : (id: id, epoch: s._connectionEpoch);
  }

  @override
  bool take({required bool recovery}) {
    if (!foreground ||
        s._otaOwner ||
        s.busy ||
        s._batteryReading != null ||
        s._connecting ||
        s._recovering ||
        s.scanInProgress ||
        s._pickerDepth > 0 ||
        s._refreshing != null ||
        (!recovery &&
            (link == null || s._userDisconnected || s._otaQuarantine))) {
      return false;
    }
    final a = RingSessionArbiter.instance;
    if (a.mode != RingSessionMode.background &&
        !(recovery &&
            s._otaQuarantine &&
            a.mode == RingSessionMode.firmwareUpdate)) {
      return false;
    }
    s._otaOwner = true;
    unawaited(s._setNativeBackgroundRecovery(false));
    s.busy = true;
    s._recoveryTimer?.cancel();
    s._recoveryTimer = null;
    a.enter(RingSessionMode.firmwareUpdate);
    s._changed();
    return true;
  }

  @override
  void release({required bool quarantine}) {
    s._otaOwner = false;
    s._otaQuarantine = quarantine;
    s.busy = false;
    final a = RingSessionArbiter.instance;
    if (quarantine) {
      a.enter(RingSessionMode.firmwareUpdate);
    } else if (a.mode == RingSessionMode.firmwareUpdate) {
      a.exitToBackground();
    }
    s._changed();
  }

  @override
  Future<FirmwareInfo> firmware() => s._sdk.getFirmwareVersion();
  @override
  Future<int> power() => s._sdk.getPower();
  @override
  Future<bool> supported() async {
    try {
      return await const MethodChannel(
            'picnique/backend',
          ).invokeMethod<bool>('rwfitOtaAvailable') ==
          true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> start(String path) => s._sdk.ringOta(path);
  @override
  Stream<double> get progress => s._sdk.onOtaProgress;
  @override
  Stream<OtaResult> get finish => s._sdk.onOtaFinish;
  @override
  Future<void> recover(
    String id,
    int? priorEpoch, {
    required bool mayReconnect,
  }) async {
    final d = s.savedDevice;
    if (d == null || s.identity(d).trim().toLowerCase() != id) {
      throw StateError('Original binding missing');
    }
    // After a process restart the global stream has no binding until selected.
    // Install listeners before SDK init; accept only a matching capability menu.
    s.device ??= d;
    await s.initialize().timeout(const Duration(seconds: 10));
    final clock = Stopwatch()..start();
    var attemptedReconnect = false;
    while (clock.elapsed < const Duration(seconds: 90) &&
        foreground &&
        s._otaOwner) {
      final actual = link;
      if (actual != null && actual.id != id) {
        throw StateError('Unexpected ring');
      }
      if (actual != null && actual.epoch != priorEpoch) return;
      if (actual == null &&
          mayReconnect &&
          !attemptedReconnect &&
          clock.elapsed >= const Duration(seconds: 4)) {
        // Try once after reboot, not while native DFU still owns the transport.
        // Never disconnect a link the SDK is restoring on its own.
        attemptedReconnect = true;
        if (!await s._sdk.isConnected().timeout(const Duration(seconds: 5))) {
          // Keep the existing binding. Do not run the normal connect pipeline:
          // it can tear down a live link, write preferences and issue battery reads.
          if (!foreground || !s._otaOwner) {
            throw StateError('Recovery interrupted');
          }
          if (Platform.isIOS) {
            await s._sdk
                .iosSetBindedStatus(true)
                .timeout(const Duration(seconds: 5));
          }
          if (!foreground || !s._otaOwner) {
            throw StateError('Recovery interrupted');
          }
          await s._sdk.reconnect(d).timeout(const Duration(seconds: 8));
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    throw TimeoutException('Ring did not return on a fresh connection');
  }
}
