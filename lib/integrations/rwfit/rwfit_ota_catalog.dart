import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:path_provider/path_provider.dart';

const _host = 'ruiwo168.com';
const _maxImage = 32 * 1024 * 1024;

String? _packageSuffix(Uri url) {
  if (url.pathSegments.isEmpty) return null;
  final name = url.pathSegments.last.toLowerCase();
  for (final ext in ['.bin', '.zip']) {
    if (name.endsWith(ext)) return ext;
  }
  return null;
}

final _version = RegExp(r'^[0-9]{1,8}\.[0-9]{1,8}\.[0-9]{1,8}$');
int compareOtaVersion(String a, String b) {
  if (!_version.hasMatch(a) || !_version.hasMatch(b)) {
    throw const FormatException('Incomparable firmware version');
  }
  final left = a.split('.').map(int.parse).toList();
  final right = b.split('.').map(int.parse).toList();
  for (var i = 0; i < 3; i++) {
    final order = left[i].compareTo(right[i]);
    if (order != 0) return order;
  }
  return 0;
}

typedef OtaRelease = ({
  String model,
  String version,
  Uri url,
  int bytes,
  String? sha256,
  String? md5,
});

bool _trusted(Uri uri) =>
    uri.scheme == 'https' &&
    uri.host == _host &&
    uri.port == 443 &&
    uri.userInfo.isEmpty &&
    !uri.hasFragment;

// Valid rows for another model never authorize a transfer. A malformed or
// ambiguous matching release cannot silently downgrade to an older candidate.
OtaRelease? selectOtaRelease(String model, String current, Object? json) {
  if (model.isEmpty ||
      model.trim() != model ||
      model.length > 128 ||
      json is! Map ||
      json['code'] != 0 ||
      json['data'] is! List) {
    throw const FormatException('Invalid firmware metadata');
  }
  compareOtaVersion(current, current);
  OtaRelease? latest;
  final rows = json['data'] as List;
  var matched = false;
  final seen = <String, OtaRelease>{};
  for (final value in rows) {
    if (value is! Map || value['deviceModel'] is! String) {
      throw const FormatException('Invalid firmware entry');
    }
    if (value['deviceModel'] != model) continue;
    matched = true;
    final version = value['toVersion'];
    if (version is! String) throw const FormatException('Missing version');
    if (compareOtaVersion(version, current) <= 0) continue;
    final size = value['size'];
    final url = Uri.tryParse(value['downloadUrl'] as String? ?? '');
    if (url == null ||
        !_trusted(url) ||
        _packageSuffix(url) == null ||
        size is! int ||
        size < 1 ||
        size > _maxImage) {
      throw const FormatException('Unsupported firmware artifact');
    }
    String? digest(String name, int length) {
      if (!value.containsKey(name)) return null;
      final d = value[name];
      if (d is! String ||
          d.length != length ||
          !RegExp(r'^[0-9a-fA-F]+$').hasMatch(d)) {
        throw const FormatException('Invalid package digest');
      }
      return d.toLowerCase();
    }

    final item = (
      model: model,
      version: version,
      url: url,
      bytes: size,
      sha256: digest('sha256', 64),
      md5: digest('md5', 32),
    );
    final key = version.split('.').map(int.parse).join('.');
    if (seen[key] != null && seen[key] != item) {
      throw const FormatException('Conflicting firmware artifacts');
    }
    seen[key] = item;
    if (latest == null || compareOtaVersion(version, latest.version) > 0) {
      latest = item;
    }
  }
  if (rows.isNotEmpty && !matched) {
    throw const FormatException('No matching model');
  }
  return latest;
}

abstract interface class OtaCatalog {
  Future<OtaRelease?> lookup(String model, String current);
  Future<String> download(OtaRelease release, void Function(double) progress);
  Future<void> discard();
}

Future<Directory> otaDirectory() async {
  final root = await getApplicationSupportDirectory();
  return Directory('${root.path}/rwfit-ota-v1').create(recursive: true);
}

class VendorOtaCatalog implements OtaCatalog {
  const VendorOtaCatalog();

  Future<T> _get<T>(
    Uri url,
    Future<T> Function(HttpClientResponse) consume,
  ) async {
    if (!_trusted(url)) throw const FormatException('Untrusted firmware host');
    final client = HttpClient()
      ..autoUncompress = false
      ..connectionTimeout = const Duration(seconds: 12);
    // The deadline covers DNS/headers AND the body and aborts the underlying IO.
    final timer = Timer(
      const Duration(minutes: 3),
      () => client.close(force: true),
    );
    try {
      final req = await client.getUrl(url);
      req.followRedirects = false;
      req.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      final resp = await req.close().timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200 ||
          (resp.headers.value(HttpHeaders.contentEncodingHeader) ??
                  'identity') !=
              'identity') {
        throw const FormatException('Unexpected firmware response');
      }
      return await consume(resp);
    } finally {
      timer.cancel();
      client.close(force: true);
    }
  }

  @override
  Future<OtaRelease?> lookup(String model, String current) {
    if (model.trim().isEmpty || model.length > 128) {
      throw const FormatException();
    }
    return _get(
      Uri.https(_host, '/api/device/getOtaListByModel', {'model': model}),
      (resp) async {
        const limit = 256 * 1024;
        if (resp.contentLength > limit) throw const FormatException();
        final data = <int>[];
        await for (final chunk in resp.timeout(const Duration(seconds: 15))) {
          if (data.length + chunk.length > limit) throw const FormatException();
          data.addAll(chunk);
        }
        return selectOtaRelease(model, current, jsonDecode(utf8.decode(data)));
      },
    );
  }

  @override
  Future<String> download(
    OtaRelease release,
    void Function(double) progress,
  ) async {
    final dir = await otaDirectory();
    return _get(
      release.url,
      (resp) =>
          stageOtaPackage(dir, release, resp, resp.contentLength, progress),
    );
  }

  @override
  Future<void> discard() async {
    final dir = await otaDirectory();
    for (final name in ['update.bin', 'update.zip', 'update.part']) {
      final file = File('${dir.path}/$name');
      if (await file.exists()) await file.delete();
    }
  }
}

/// Stage bytes without extracting, rewriting or guessing the hardware protocol.
/// Kept separate so size, contents and cleanup are testable without network IO.
Future<String> stageOtaPackage(
  Directory dir,
  OtaRelease release,
  Stream<List<int>> body,
  int declaredLength,
  void Function(double) progress,
) async {
  final ext = _packageSuffix(release.url);
  if (!_trusted(release.url) ||
      ext == null ||
      release.bytes < 1 ||
      release.bytes > _maxImage ||
      (declaredLength >= 0 && declaredLength != release.bytes)) {
    throw const FormatException('Invalid firmware length or source');
  }
  final tmp = File('${dir.path}/update.part');
  final dest = File('${dir.path}/update$ext');
  try {
    final output = await tmp.open(mode: FileMode.write);
    try {
      var n = 0;
      await for (final chunk in body.timeout(const Duration(seconds: 18))) {
        n += chunk.length;
        if (n > release.bytes) {
          throw const FormatException('Oversized firmware');
        }
        await output.writeFrom(chunk);
        progress(n / release.bytes);
      }
      if (n != release.bytes) throw const FormatException('Truncated firmware');
      await output.flush();
    } finally {
      await output.close();
    }
    if ((release.sha256 != null &&
            (await crypto.sha256.bind(tmp.openRead()).first).toString() !=
                release.sha256) ||
        (release.md5 != null &&
            (await crypto.md5.bind(tmp.openRead()).first).toString() !=
                release.md5)) {
      throw const FormatException('Firmware digest mismatch');
    }
    return (await tmp.rename(dest.path)).path;
  } finally {
    if (await tmp.exists()) await tmp.delete();
  }
}
