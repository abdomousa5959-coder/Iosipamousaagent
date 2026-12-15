import 'dart:io';

import 'package:flutter/services.dart';

/// The few platform bits Flutter has no built-in for: posting a notification,
/// copying a finished download into the phone's public Downloads folder, and
/// quitting the app.
class Native {
  static const MethodChannel _ch = MethodChannel('mode_agent/native');

  static Future<void> notify(String title, String body) async {
    try {
      await _ch.invokeMethod<void>('notify', <String, String>{'title': title, 'body': body});
    } catch (_) {}
  }

  static Future<void> requestNotificationPermission() async {
    try {
      await _ch.invokeMethod<void>('requestNotificationPermission');
    } catch (_) {}
  }

  static Future<String> saveToDownloads(String path, String name, String mime) async {
    try {
      final String? out = await _ch.invokeMethod<String>('saveToDownloads', <String, String>{
        'path': path,
        'name': name,
        'mime': mime,
      });
      return out ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<void> openUrl(String url) async {
    try {
      await _ch.invokeMethod<void>('openUrl', <String, String>{'url': url});
    } catch (_) {}
  }

  static Future<void> keepAwake(bool on) async {
    try {
      await _ch.invokeMethod<void>('keepAwake', <String, bool>{'on': on});
    } catch (_) {}
  }

  static Future<void> exitApp() async {
    try {
      await _ch.invokeMethod<void>('exitApp');
    } catch (_) {}
  }
}

/// Read a picked file's bytes without blocking the UI thread for long.
Future<List<int>> readFileBytes(String path) => File(path).readAsBytes();
