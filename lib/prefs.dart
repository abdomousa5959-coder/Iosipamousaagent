import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small typed layer over the platform key/value store, plus the rolling error
/// log the Settings screen shows.
class Prefs {
  Prefs._(this._sp);

  final SharedPreferences _sp;

  static const String kServer = 'server';
  static const String kJwt = 'jwt';
  static const String kSession = 'session';
  static const String kEmail = 'email';
  static const String kUser = 'user';
  static const String kPassword = 'password';
  static const String kDeviceId = 'deviceId';
  static const String kConvs = 'convs';
  static const String kDeleted = 'deleted';
  static const String kTheme = 'theme';
  static const String kLang = 'lang';
  static const String kAwake = 'awake';
  static const String kAutoscroll = 'autoscroll';
  static const String kNotify = 'notify';
  static const String kLastChat = 'lastChat';

  static Future<Prefs> open() async {
    final SharedPreferences sp = await SharedPreferences.getInstance();
    return Prefs._(sp);
  }

  String str(String key, [String def = '']) => _sp.getString(key) ?? def;

  Future<void> setStr(String key, String value) => _sp.setString(key, value);

  bool flag(String key, [bool def = false]) => _sp.getBool(key) ?? def;

  Future<void> setFlag(String key, bool value) => _sp.setBool(key, value);

  Future<void> remove(String key) => _sp.remove(key);

  Future<void> clear() => _sp.clear();

  List<String> strList(String key) {
    final String raw = str(key);
    if (raw.isEmpty) return <String>[];
    try {
      final dynamic v = jsonDecode(raw);
      if (v is List) return v.map((dynamic e) => e.toString()).toList();
    } catch (_) {}
    return <String>[];
  }

  Future<void> setStrList(String key, List<String> value) =>
      _sp.setString(key, jsonEncode(value));

  String logKey(String cid) => 'log:$cid';
}

/// Rolling error log, capped the same way the original client capped it.
class ErrorLog {
  static File? _file;
  static int _cachedLength = -1;

  static Future<File> _open() async {
    if (_file != null) return _file!;
    final Directory dir = await getApplicationDocumentsDirectory();
    _file = File('${dir.path}/errors.log');
    return _file!;
  }

  static Future<void> add(String message) async {
    try {
      final File f = await _open();
      final int len = await f.exists() ? await f.length() : 0;
      if (len > 200000) await f.delete();
      final DateTime now = DateTime.now();
      final String stamp =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
      await f.writeAsString('$stamp  $message\n', mode: FileMode.append, flush: true);
      _cachedLength = -1;
    } catch (_) {
      // Never let logging break the app.
    }
  }

  static Future<String> read({int lines = 40}) async {
    try {
      final File f = await _open();
      if (!await f.exists()) return '';
      final List<String> all = await f.readAsLines();
      final List<String> tail = all.length > lines ? all.sublist(all.length - lines) : all;
      return tail.join('\n');
    } catch (e) {
      return '!$e';
    }
  }

  static Future<void> clear() async {
    try {
      final File f = await _open();
      if (await f.exists()) await f.delete();
      _cachedLength = -1;
    } catch (_) {}
  }

  static int get lastLength => _cachedLength;
}
