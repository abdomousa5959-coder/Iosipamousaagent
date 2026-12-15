import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import 'prefs.dart';

/// A device fingerprint that survives a reinstall where the platform allows it,
/// built the same way the original client built it: a hash of hardware fields.
class DeviceKey {
  static const String fileName = '.dkey';
  static const String prefix = 'dk_';
  static String? _cachedHardware;
  static String? _cachedFull;

  static Future<List<File>> _candidates() async {
    final List<File> out = <File>[];
    try {
      final Directory? ext = await getExternalStorageDirectory();
      if (ext != null) out.add(File('${ext.path}/$fileName'));
    } catch (_) {}
    try {
      final Directory docs = await getApplicationDocumentsDirectory();
      out.add(File('${docs.path}/$fileName'));
    } catch (_) {}
    try {
      final Directory support = await getApplicationSupportDirectory();
      out.add(File('${support.path}/$fileName'));
    } catch (_) {}
    return out;
  }

  static Future<String?> _readFile() async {
    for (final File f in await _candidates()) {
      try {
        if (await f.exists()) {
          final int len = await f.length();
          if (len > 0 && len < 200) {
            final String v = (await f.readAsString()).trim();
            if (v.startsWith(prefix) && v.length >= 10) return v;
          }
        }
      } catch (_) {}
    }
    return null;
  }

  static Future<void> _writeFiles(String value) async {
    for (final File f in await _candidates()) {
      try {
        await f.parent.create(recursive: true);
        await f.writeAsString(value, flush: true);
      } catch (_) {}
    }
  }

  static Future<AndroidDeviceInfo?> _info() async {
    try {
      final DeviceInfoPlugin p = DeviceInfoPlugin();
      return await p.androidInfo;
    } catch (_) {
      return null;
    }
  }

  static String _shortHash(String s) {
    final String hex = sha256.convert(utf8.encode(s)).toString();
    return hex.substring(0, 24);
  }

  /// Hardware-only fingerprint: stable across reinstall of this app.
  static Future<String> hardwareFingerprint() async {
    if (_cachedHardware != null) return _cachedHardware!;
    final AndroidDeviceInfo? i = await _info();
    if (i == null) {
      _cachedHardware = '$prefix${_shortHash('unknown-device')}';
      return _cachedHardware!;
    }
    final StringBuffer sb = StringBuffer()
      ..write(i.board)
      ..write('|')
      ..write(i.brand)
      ..write('|')
      ..write(i.device)
      ..write('|')
      ..write(i.hardware)
      ..write('|')
      ..write(i.manufacturer)
      ..write('|')
      ..write(i.model)
      ..write('|')
      ..write(i.product)
      ..write('|')
      ..write(i.fingerprint)
      ..write('|')
      ..write(i.supportedAbis.join(','));
    _cachedHardware = '$prefix${_shortHash(sb.toString())}';
    return _cachedHardware!;
  }

  /// Hardware plus the platform's ANDROID_ID, for the account-restore path.
  static Future<String?> fullFingerprint() async {
    if (_cachedFull != null) return _cachedFull;
    final String hw = await hardwareFingerprint();
    final AndroidDeviceInfo? i = await _info();
    final String aid = (i?.id ?? '').trim();
    if (aid.isEmpty) {
      _cachedFull = hw;
      return _cachedFull;
    }
    _cachedFull = '$prefix${_shortHash('$hw|$aid')}';
    return _cachedFull;
  }

  /// Stored fingerprint first, then the file copy, then the hardware hash.
  static Future<String> deviceId(Prefs prefs) async {
    final String stored = prefs.str(Prefs.kDeviceId);
    if (stored.startsWith(prefix) && stored.length >= 16) return stored;

    final String? fromFile = await _readFile();
    if (fromFile != null) {
      await prefs.setStr(Prefs.kDeviceId, fromFile);
      return fromFile;
    }

    final String hw = await hardwareFingerprint();
    await prefs.setStr(Prefs.kDeviceId, hw);
    await _writeFiles(hw);
    return hw;
  }
}
