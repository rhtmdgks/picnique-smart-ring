// Source: colmi_r02_client/colmi_r02_client/set_time.py (MIT)
// Source: colmi_r06_fbp Command.setDateTime (BSD-3-Clause)

import 'package:flutter/foundation.dart';

import '../capability/ring_probe_capabilities.dart';
import '../codec/packet_codec.dart';
import '../ring_protocol_constants.dart';
import '../time/ring_clock_codec.dart';
import '../transport/ring_command_queue.dart';

/// Outcome of a 0x01 setTime transaction.
///
/// Distinguishes "write acked + capability response parsed" from "write went
/// out but no/invalid capability reply" — callers must not treat a swallowed
/// failure as SDK-ready (the old `catch (_) => null` did exactly that).
class SetTimeResult {
  const SetTimeResult._({
    required this.synced,
    this.capabilities,
    this.error,
  });

  const SetTimeResult.success(RingProbeCapabilities caps)
      : this._(synced: true, capabilities: caps);

  /// Time write delivered, but the reply carried no parseable capabilities.
  const SetTimeResult.syncedWithoutCapabilities()
      : this._(synced: true);

  const SetTimeResult.failure(String error)
      : this._(synced: false, error: error);

  /// True when the ring acknowledged the clock write.
  final bool synced;
  final RingProbeCapabilities? capabilities;
  final String? error;
}

class SetTimeCommand {
  SetTimeCommand(this._queue, {Clock clock = const SystemClock()})
      : _clock = clock;

  final RingCommandQueue _queue;
  final Clock _clock;

  /// Sync ring clock + parse 0x01 capability probe (QRing-style).
  ///
  /// Sends **local** wall time — activity/sleep parsers and Gadgetbridge treat
  /// the ring calendar day as local. UTC here shifted the KST day boundary to
  /// 09:00, so "today" activity kept yesterday's totals past local midnight.
  ///
  /// Throws [RingCommandException] on write/response failure — callers decide
  /// how to degrade; nothing is swallowed here.
  Future<SetTimeResult> executeChecked([DateTime? target]) async {
    final local = target ?? _clock.now();
    assert(local.year >= 2000);
    final subData = [...RingClockCodec.encodeBcdLocalClock(local), 1];
    final packet = PacketCodec.makePacket(
      RingProtocolConstants.cmdSetDateTime,
      subData,
    );
    debugPrint(RingClockCodec.describeSync(local));
    final response = await _queue.transact(
      RingProtocolConstants.cmdSetDateTime,
      packet,
      timeout: const Duration(seconds: 3),
    );
    if (response.length < 15 ||
        (response[0] & 0xff) != RingProtocolConstants.cmdSetDateTime) {
      return const SetTimeResult.syncedWithoutCapabilities();
    }
    return SetTimeResult.success(
      RingProbeCapabilities.fromSetTimeResponse(response),
    );
  }

  /// Legacy shape — returns capabilities or null. Kept for existing callers;
  /// unlike the old version this **propagates** transaction errors.
  Future<RingProbeCapabilities?> execute([DateTime? target]) async {
    final result = await executeChecked(target);
    return result.capabilities;
  }
}
