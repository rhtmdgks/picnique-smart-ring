import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter/services.dart';
import '../../db/app_db.dart';
import '../rwfit/ring_backend.dart';

class AppleHealthStatus {
  const AppleHealthStatus(this.available, this.hr, this.bo);
  factory AppleHealthStatus.decode(Map<dynamic, dynamic>? raw) =>
      AppleHealthStatus(
        raw?['available'] == true,
        raw?['hr'] as String? ?? 'unknown',
        raw?['bo'] as String? ?? 'unknown',
      );
  final bool available;
  final String hr, bo;
  bool get mayWrite => available && (hr == 'authorized' || bo == 'authorized');
}

enum AppleHealthExport { synced, noSamples, noRing, noPermission }

/// Deliberate, local transfer. Never exports global chart/cache data or demo fixtures.
/// Use the current paired RWFit ring's SDK archive, which records its identity and measurement time.
class RingAppleHealthService {
  const RingAppleHealthService();
  static const _channel = MethodChannel('picnique/apple_health');
  Future<AppleHealthStatus> status() async =>
      AppleHealthStatus.decode(await _channel.invokeMapMethod('status'));
  Future<AppleHealthStatus> authorize() async =>
      AppleHealthStatus.decode(await _channel.invokeMapMethod('authorize'));

  Future<AppleHealthExport> exportLatest() async {
    final permission = await status();
    if (!permission.mayWrite) return AppleHealthExport.noPermission;
    final session = RingBackend.rwfit;
    final ring = session?.savedDevice;
    if (session == null || ring == null) return AppleHealthExport.noRing;
    final id = session.identity(ring);
    if (id.trim().isEmpty) return AppleHealthExport.noRing;
    await session.store.prepare();
    final rows = await latestSamples(
      session.store.db,
      id,
      permission,
      DateTime.now(),
    );
    final current = session.savedDevice;
    if (current == null || session.identity(current) != id) {
      return AppleHealthExport.noRing;
    }
    if (rows.isEmpty) return AppleHealthExport.noSamples;
    if (await _channel.invokeMethod<bool>('export', rows) != true) {
      throw StateError('No HealthKit write confirmation');
    }
    return AppleHealthExport.synced;
  }

  /// At most one real, unambiguous sample per authorized type. The identity is never exposed to Health.
  static Future<List<Map<String, Object>>> latestSamples(
    AppDatabase db,
    String id,
    AppleHealthStatus permission,
    DateTime now,
  ) async {
    final rows = <Map<String, Object>>[];
    if (!permission.available || id.trim().isEmpty) return rows;
    for (final kind in ['hr', 'bo']) {
      if ((kind == 'hr' ? permission.hr : permission.bo) != 'authorized') {
        continue;
      }
      final key = kind == 'hr' ? 'hr' : 'bloodOxy';
      final maximum = kind == 'hr' ? 300 : 100;
      final values = await db
          .customSelect(
            r"""
        WITH samples AS (
          SELECT json_extract(item.value, '$.time') AS seconds,
                 json_extract(item.value, ?) AS value
          FROM rwfit_source_records AS archive, json_each(archive.payload, '$.items') AS item
          WHERE archive.device_id = ? AND archive.kind = ? AND archive.projection = 'chart'
            AND item.type = 'object'
            AND json_type(item.value, '$.time') = 'integer' AND json_type(item.value, ?) = 'integer'
        )
        SELECT seconds, min(value) AS value FROM samples WHERE seconds BETWEEN 1 AND ?
          AND value BETWEEN 1 AND ? GROUP BY seconds HAVING min(value) = max(value)
        ORDER BY seconds DESC LIMIT 1
      """,
            variables: [
              Variable.withString('\$.$key'),
              Variable.withString(id),
              Variable.withString(kind),
              Variable.withString('\$.$key'),
              Variable.withInt(now.millisecondsSinceEpoch ~/ 1000),
              Variable.withInt(maximum),
            ],
          )
          .getSingleOrNull();
      if (values == null) continue;
      final epoch = values.read<int>('seconds');
      final digest = sha256
          .convert(
            utf8.encode(jsonEncode(['rwfit', id.toLowerCase(), kind, epoch])),
          )
          .toString();
      rows.add({
        'kind': kind,
        'value': values.read<int>('value'),
        'seconds': epoch,
        'syncId': digest,
      });
    }
    return rows;
  }
}
