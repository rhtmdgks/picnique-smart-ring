part of 'rwfit_session.dart';

enum RwfitMeasurementBlock {
  disconnected,
  busy,
  notReady,
  syncPending,
  syncFailed,
}

class RwfitMeasurementUnavailable implements Exception {
  const RwfitMeasurementUnavailable(this.reason);

  final RwfitMeasurementBlock reason;
}

extension RwfitMeasurementRequest on RwfitSession {
  static const _preparationLimit = Duration(seconds: 25);

  bool get measurementIsWaitingOnHistory => syncing || refreshInFlight;

  /// At most one queued manual action. Cancelling preparation never starts a
  /// sensor, and an issued start is never repeated by this request.
  Future<RealtimeData?> requestMeasurement(
    RealtimeMetric metric, {
    required ValueListenable<bool> cancelled,
    required bool Function() isVisible,
    required VoidCallback onAccepted,
  }) async {
    final target = device;
    if (target == null ||
        userDisconnected ||
        _disconnecting ||
        (!ready && !_recoverEnabled && !_connecting)) {
      throw const RwfitMeasurementUnavailable(
        RwfitMeasurementBlock.disconnected,
      );
    }
    final identityAtTap = identity(target).toLowerCase();
    if (identityAtTap.isEmpty || linkNeedsAttention) {
      throw const RwfitMeasurementUnavailable(RwfitMeasurementBlock.notReady);
    }
    if (_manualRequestPending ||
        _otaLocked ||
        RingSessionArbiter.instance.mode == RingSessionMode.rosaryTouch) {
      throw RwfitMeasurementUnavailable(
        measurementIsWaitingOnHistory
            ? RwfitMeasurementBlock.syncPending
            : RwfitMeasurementBlock.busy,
      );
    }

    final waitedForHistory = measurementIsWaitingOnHistory;
    final historyEpoch = _connectionEpoch;
    final arbiter = RingSessionArbiter.instance;
    final signal = Completer<void>();
    final timer = Timer(_preparationLimit, () {
      if (!signal.isCompleted) {
        signal.completeError(
          RwfitMeasurementUnavailable(
            measurementIsWaitingOnHistory
                ? RwfitMeasurementBlock.syncPending
                : ready
                ? RwfitMeasurementBlock.busy
                : RwfitMeasurementBlock.notReady,
          ),
        );
      }
    });
    bool samePeer() =>
        device != null && identity(device!).toLowerCase() == identityAtTap;
    bool cancelledBeforeStart() =>
        cancelled.value || !_appForeground || !isVisible();
    bool sameHistoryLink() =>
        identical(device, target) && _connectionEpoch == historyEpoch;
    // Transfer from waiting to the session lock without an intervening await.
    bool canBegin() =>
        ready &&
        !measurementIsWaitingOnHistory &&
        !busy &&
        !connecting &&
        !recovering &&
        !scanInProgress &&
        _pickerDepth == 0 &&
        arbiter.backgroundOpsAllowed;

    void recheck() {
      if (signal.isCompleted) return;
      if (cancelledBeforeStart()) {
        signal.complete();
      } else if (_disposed || userDisconnected || !samePeer()) {
        signal.completeError(
          const RwfitMeasurementUnavailable(RwfitMeasurementBlock.disconnected),
        );
      } else if (waitedForHistory && !sameHistoryLink()) {
        signal.completeError(
          const RwfitMeasurementUnavailable(RwfitMeasurementBlock.notReady),
        );
      } else if (waitedForHistory &&
          !measurementIsWaitingOnHistory &&
          syncError != null) {
        signal.completeError(
          const RwfitMeasurementUnavailable(RwfitMeasurementBlock.syncFailed),
        );
      } else if (linkNeedsAttention ||
          (!ready && _recoverySpent && !recovering)) {
        signal.completeError(
          const RwfitMeasurementUnavailable(RwfitMeasurementBlock.notReady),
        );
      } else if (_otaLocked || arbiter.mode == RingSessionMode.rosaryTouch) {
        signal.completeError(
          const RwfitMeasurementUnavailable(RwfitMeasurementBlock.busy),
        );
      } else if (canBegin()) {
        signal.complete();
      }
    }

    _manualRequestPending = true;
    addListener(recheck);
    arbiter.addListener(recheck);
    cancelled.addListener(recheck);
    late final Future<RealtimeData> started;
    try {
      _scheduleRecovery();
      recheck();
      await signal.future;
      if (cancelledBeforeStart()) return null;
      if (!samePeer() ||
          userDisconnected ||
          (waitedForHistory && !sameHistoryLink()) ||
          !canBegin()) {
        throw const RwfitMeasurementUnavailable(RwfitMeasurementBlock.notReady);
      }
      started = measure(metric, onAccepted: onAccepted);
    } finally {
      timer.cancel();
      removeListener(recheck);
      arbiter.removeListener(recheck);
      cancelled.removeListener(recheck);
      _manualRequestPending = false;
      _changed();
    }
    return started;
  }
}
