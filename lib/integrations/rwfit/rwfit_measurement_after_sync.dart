part of 'rwfit_session.dart';

enum RwfitHistoryMeasurementBlock {
  alreadyWaitingOrTimedOut,
  linkChanged,
  syncFailed,
}

class RwfitMeasurementHistoryBlocked implements Exception {
  const RwfitMeasurementHistoryBlocked(this.reason);

  final RwfitHistoryMeasurementBlock reason;
}

extension RwfitMeasurementAfterSync on RwfitSession {
  static const _historyWaitLimit = Duration(seconds: 25);

  bool get measurementIsWaitingOnHistory => syncing || refreshInFlight;

  /// Reserve at most one user tap behind the current history transfer. A
  /// second tap cannot start a different metric from the same reservation.
  Future<bool> measureAfterCurrentHistory(
    RealtimeMetric metric, {
    required ValueListenable<bool> cancelled,
    required bool Function() isVisible,
    required VoidCallback onStarting,
  }) async {
    bool leftScreen() => cancelled.value || !_appForeground || !isVisible();
    if (leftScreen()) return false;
    final batteryRead = _batteryReading;
    if (batteryRead != null && !_connecting) {
      final link = device;
      final epoch = _connectionEpoch;
      await batteryRead;
      if (leftScreen()) return false;
      if (epoch != _connectionEpoch || !identical(link, device)) {
        throw const RwfitMeasurementHistoryBlocked(
          RwfitHistoryMeasurementBlock.linkChanged,
        );
      }
    }
    final waitedForLink = waitingForSavedRingReady;
    if (_disposed || userDisconnected || (!ready && !waitedForLink)) {
      throw const RwfitMeasurementHistoryBlocked(
        RwfitHistoryMeasurementBlock.linkChanged,
      );
    }
    if (_measurementWaitingForHistory) {
      throw const RwfitMeasurementHistoryBlocked(
        RwfitHistoryMeasurementBlock.alreadyWaitingOrTimedOut,
      );
    }
    if (!measurementIsWaitingOnHistory && !waitedForLink && !_recovering) {
      onStarting();
      await measure(metric);
      return true;
    }

    final link = device;
    final epoch = _connectionEpoch;
    var waitedForHistory = measurementIsWaitingOnHistory;
    bool sameLink() =>
        !_disposed &&
        !userDisconnected &&
        (ready || (waitedForLink && waitingForSavedRingReady)) &&
        link != null &&
        identical(device, link) &&
        _connectionEpoch == epoch;
    bool canStart() =>
        ready &&
        !_recovering &&
        !_connecting &&
        !busy &&
        _batteryReading == null &&
        !measurementIsWaitingOnHistory;
    final waiter = Completer<void>();
    void onChanged() {
      waitedForHistory |= measurementIsWaitingOnHistory;
      if (!waiter.isCompleted && (leftScreen() || !sameLink() || canStart())) {
        waiter.complete();
      }
    }

    _measurementWaitingForHistory = true;
    addListener(onChanged);
    cancelled.addListener(onChanged);
    Future<void>? operation;
    try {
      onChanged();
      await waiter.future.timeout(
        _historyWaitLimit,
        onTimeout: () => throw RwfitMeasurementHistoryBlocked(
          measurementIsWaitingOnHistory
              ? RwfitHistoryMeasurementBlock.alreadyWaitingOrTimedOut
              : RwfitHistoryMeasurementBlock.linkChanged,
        ),
      );
      if (leftScreen()) return false;
      if (!sameLink() || !canStart()) {
        throw const RwfitMeasurementHistoryBlocked(
          RwfitHistoryMeasurementBlock.linkChanged,
        );
      }
      if (waitedForHistory && syncError != null) {
        throw const RwfitMeasurementHistoryBlocked(
          RwfitHistoryMeasurementBlock.syncFailed,
        );
      }
      // Acquire the existing measurement lock before releasing the reservation
      // so the controller cannot start another history transfer in between.
      onStarting();
      operation = measure(metric);
    } finally {
      removeListener(onChanged);
      cancelled.removeListener(onChanged);
      _measurementWaitingForHistory = false;
      _changed();
    }
    await operation;
    return true;
  }
}
