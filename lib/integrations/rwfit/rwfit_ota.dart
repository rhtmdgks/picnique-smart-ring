import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:rwfit_ble/rwfit_ble.dart';

import 'rwfit_ota_catalog.dart';

typedef OtaLink = ({String id, int epoch});
typedef OtaPending = ({String id, String model, String base, String target});

enum OtaPhase {
  idle,
  checking,
  available,
  current,
  downloading,
  transferring,
  verifying,
  installed,
  unavailable,
  busy,
  lowBattery,
  error,
  rejected,
  uncertain,
}

abstract interface class OtaPort {
  OtaLink? get link;
  bool get foreground;
  bool take({required bool recovery});
  void release({required bool quarantine});
  Future<FirmwareInfo> firmware();
  Future<int> power();
  Future<bool> supported();
  Stream<double> get progress;
  Stream<OtaResult> get finish;
  Future<void> start(String path);
  Future<void> recover(
    String id,
    int? priorEpoch, {
    required bool mayReconnect,
  });
}

abstract interface class OtaJournal {
  Future<OtaPending?> read();
  Future<void> write(OtaPending entry);
  Future<void> clear();
}

class FileOtaJournal implements OtaJournal {
  Future<File> get _file async =>
      File('${(await otaDirectory()).path}/pending.json');
  @override
  Future<OtaPending?> read() async {
    final f = await _file;
    if (!await f.exists()) return null;
    final j = jsonDecode(await f.readAsString()) as Map;
    final p = (
      id: j['ring'] as String,
      model: j['model'] as String,
      base: j['from'] as String,
      target: j['to'] as String,
    );
    if (p.id.isEmpty ||
        p.model.isEmpty ||
        compareOtaVersion(p.target, p.base) <= 0) {
      throw const FormatException('Invalid OTA recovery record');
    }
    return p;
  }

  @override
  Future<void> write(OtaPending entry) async {
    final f = await _file;
    if (await f.exists()) throw StateError('Another OTA is pending');
    final tmp = File('${f.path}.new');
    await tmp.writeAsString(
      jsonEncode({
        'ring': entry.id,
        'model': entry.model,
        'from': entry.base,
        'to': entry.target,
      }),
      flush: true,
    );
    await tmp.rename(f.path);
  }

  @override
  Future<void> clear() async {
    final f = await _file;
    if (await f.exists()) await f.delete();
  }
}

/// One coordinator per physical RWFit session, not per route. The SDK has no
/// transfer IDs and no cancel API. A missing completion is never success.
class RwfitOta extends ChangeNotifier {
  RwfitOta(
    this.port, {
    this.catalog = const VendorOtaCatalog(),
    OtaJournal? journal,
    this.transferDeadline = const Duration(minutes: 8),
  }) : journal = journal ?? FileOtaJournal();
  final OtaPort port;
  final OtaCatalog catalog;
  final OtaJournal journal;
  final Duration transferDeadline;
  static const _rpc = Duration(seconds: 10);
  OtaPhase phase = OtaPhase.idle;
  FirmwareInfo? current;
  OtaRelease? candidate;
  OtaPending? pending;
  OtaLink? checkedLink;
  int? _startEpoch;
  bool active = false;
  double? fraction;
  int? sdkCode;
  bool _journalError = false;
  bool _nativeTerminal = false;
  bool get recoveryOnly => pending != null || _journalError;
  bool get fresh => checkedLink != null && checkedLink == port.link;
  void _set(OtaPhase next) {
    phase = next;
    notifyListeners();
  }

  Future<void> restore() async {
    try {
      pending = await journal.read();
    } catch (_) {
      _journalError = true;
    }
    if (recoveryOnly) {
      port.release(quarantine: true);
      _set(OtaPhase.uncertain);
    }
  }

  void _same(OtaLink link) {
    if (port.link != link || !port.foreground) throw StateError('Link changed');
  }

  Future<FirmwareInfo> _read(OtaLink link) async {
    _same(link);
    final info = await port.firmware().timeout(_rpc);
    _same(link);
    if (info.deviceClazz.trim().isEmpty ||
        info.deviceClazz != info.deviceClazz.trim() ||
        info.deviceClazz.length > 128) {
      throw const FormatException('Missing model');
    }
    compareOtaVersion(info.deviceNo, info.deviceNo);
    return info;
  }

  Future<void> check() async {
    if (active || recoveryOnly) return;
    final link = port.link;
    if (link == null || !port.take(recovery: false)) {
      _set(OtaPhase.busy);
      return;
    }
    active = true;
    candidate = null;
    current = null;
    checkedLink = null;
    fraction = null;
    sdkCode = null;
    _set(OtaPhase.checking);
    try {
      final info = await _read(link);
      final item = await catalog.lookup(info.deviceClazz, info.deviceNo);
      _same(link);
      checkedLink = link;
      current = info;
      candidate = item;
      final supported = item == null || await port.supported().timeout(_rpc);
      _same(link);
      _set(
        item == null
            ? OtaPhase.current
            : !supported
            ? OtaPhase.unavailable
            : OtaPhase.available,
      );
    } catch (_) {
      candidate = null;
      _set(OtaPhase.error);
    } finally {
      active = false;
      port.release(quarantine: false);
      notifyListeners();
    }
  }

  Future<void> install() async {
    if (active || recoveryOnly || phase != OtaPhase.available) return;
    final link = checkedLink;
    final item = candidate;
    final base = current?.deviceNo;
    if (link == null || item == null || base == null || !fresh) {
      _set(OtaPhase.error);
      return;
    }
    if (!port.take(recovery: false)) {
      _set(OtaPhase.busy);
      return;
    }
    active = true;
    sdkCode = null;
    fraction = null;
    _nativeTerminal = false;
    var dispatched = false;
    var armed = false;
    final listeners = <StreamSubscription<dynamic>>[];
    final terminal = Completer<OtaResult>();
    Future<void> preflight() async {
      final f = await _read(link);
      if (f.deviceClazz != item.model ||
          f.deviceNo != base ||
          compareOtaVersion(item.version, f.deviceNo) <= 0) {
        throw const FormatException('Release no longer applies');
      }
      final power = await port.power().timeout(_rpc);
      _same(link);
      if (power < 50 || power > 100) throw OtaPhase.lowBattery;
      if (!await port.supported().timeout(_rpc)) throw OtaPhase.unavailable;
      _same(link);
    }

    try {
      _set(OtaPhase.downloading);
      await preflight();
      final again = await catalog.lookup(item.model, base);
      _same(link);
      if (again != item) throw const FormatException('Vendor catalog changed');
      final path = await catalog.download(item, (v) {
        _same(link);
        fraction = v;
        notifyListeners();
      });
      await preflight();
      final entry = (
        id: link.id,
        model: item.model,
        base: base,
        target: item.version,
      );
      try {
        await journal.write(entry);
      } catch (_) {
        // A prior marker or a partially completed storage operation is not
        // permission to launch. Read it before deciding whether the link is safe.
        try {
          pending = await journal.read();
        } catch (_) {
          _journalError = true;
        }
        if (recoveryOnly) {
          _set(OtaPhase.uncertain);
          return;
        }
        rethrow;
      }
      pending = entry;
      _startEpoch = link.epoch;
      _same(link);
      void finish(OtaResult result) {
        if (armed && !terminal.isCompleted) terminal.complete(result);
      }

      void streamFault(Object _) => finish(const OtaResult(success: false));
      listeners.add(
        port.finish.listen(
          finish,
          onError: streamFault,
          onDone: () => streamFault(StateError('Completion stream closed')),
        ),
      );
      listeners.add(
        port.progress.listen((v) {
          if (!armed ||
              terminal.isCompleted ||
              !v.isFinite ||
              v < 0 ||
              v > 1 ||
              (fraction != null && v < fraction!)) {
            return;
          }
          fraction = v;
          notifyListeners();
        }, onError: streamFault),
      );
      fraction = null;
      _set(OtaPhase.transferring);
      _same(link);
      armed = true;
      dispatched = true;
      final responses = await Future.wait<Object?>([
        port.start(path).timeout(_rpc).then<Object?>((_) => null),
        terminal.future.timeout(transferDeadline),
      ], eagerError: true);
      armed = false;
      final result = responses[1] as OtaResult;
      _nativeTerminal = result.success || result.code != null;
      if (!result.success) {
        sdkCode = result.code;
        throw sdkCode == null ? OtaPhase.uncertain : OtaPhase.rejected;
      }
      _set(OtaPhase.verifying);
      await _verify(entry, priorEpoch: link.epoch);
    } catch (e) {
      if (dispatched) {
        _set(e == OtaPhase.rejected ? OtaPhase.rejected : OtaPhase.uncertain);
      } else {
        if (pending != null) {
          try {
            await journal.clear();
            pending = null;
          } catch (_) {
            _journalError = true;
          }
        }
        _set(
          recoveryOnly
              ? OtaPhase.uncertain
              : e is OtaPhase
              ? e
              : OtaPhase.error,
        );
      }
    } finally {
      armed = false;
      // cancel() detaches each Dart listener immediately. The cleanup Future of
      // a shared EventChannel is transport bookkeeping, not an OTA result.
      for (final sub in listeners) {
        unawaited(sub.cancel().catchError((Object _) {}));
      }
      if (!terminal.isCompleted) {
        terminal.complete(const OtaResult(success: false));
      }
      // An unconfirmed native job might still be reading its path.
      if (!recoveryOnly) {
        try {
          await catalog.discard();
        } catch (_) {}
      }
      active = false;
      port.release(quarantine: recoveryOnly);
      notifyListeners();
    }
  }

  Future<void> _verify(OtaPending entry, {required int? priorEpoch}) async {
    await port.recover(entry.id, priorEpoch, mayReconnect: _nativeTerminal);
    final link = port.link;
    if (link == null || link.id != entry.id || link.epoch == priorEpoch) {
      throw StateError('No fresh ring link');
    }
    final actual = await _read(link);
    final applied = actual.deviceNo == entry.target;
    final confirmedRejection = sdkCode != null && actual.deviceNo == entry.base;
    if (actual.deviceClazz != entry.model || !(applied || confirmedRejection)) {
      throw StateError('Target version has not been verified');
    }
    await journal.clear();
    pending = null;
    _startEpoch = null;
    checkedLink = link;
    current = actual;
    candidate = null;
    _set(applied ? OtaPhase.installed : OtaPhase.rejected);
  }

  // Recovery is an explicit read-only operation. Never starts another flash.
  Future<void> verifyPending() async {
    if (!recoveryOnly || active || !port.take(recovery: true)) return;
    active = true;
    _set(OtaPhase.verifying);
    try {
      if (_journalError) {
        // A transient storage error must not permanently lock the rest of the app.
        // Retry the read only. Never discard an unreadable or contradictory marker.
        pending = await journal.read();
        _journalError = false;
      }
      final entry = pending;
      if (entry == null) {
        _set(OtaPhase.idle);
        return;
      }
      await _verify(entry, priorEpoch: _startEpoch);
      try {
        await catalog.discard();
      } catch (_) {}
    } catch (_) {
      _set(OtaPhase.uncertain);
    } finally {
      active = false;
      port.release(quarantine: recoveryOnly);
      notifyListeners();
    }
  }
}
