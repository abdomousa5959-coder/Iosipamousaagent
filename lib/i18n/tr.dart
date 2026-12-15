import 'dart:ui' show PlatformDispatcher;

import 'dict.dart';

/// Language codes, in the same order the original app used them.
const List<String> kLangCodes = <String>[
  'system',
  'ar',
  'en',
  'fr',
  'es',
  'de',
  'tr',
  'ru',
  'hi',
  'ur',
  'id',
];

const List<String> kLangNames = <String>[
  'لغة الجهاز',
  'العربية',
  'English',
  'Français',
  'Español',
  'Deutsch',
  'Türkçe',
  'Русский',
  'हिन्दी',
  'اردو',
  'Bahasa Indonesia',
];

/// Translation column order used by [kDict].
const List<String> kColumns = <String>['en', 'fr', 'es', 'de', 'tr', 'ru', 'hi', 'ur', 'id'];

/// Plural units per language: chats, files, messages, questions.
const Map<String, List<String>> _units = <String, List<String>>{
  'en': <String>['chats', 'files', 'messages', 'questions'],
  'fr': <String>['discussions', 'fichiers', 'messages', 'questions'],
  'es': <String>['chats', 'archivos', 'mensajes', 'preguntas'],
  'de': <String>['Chats', 'Dateien', 'Nachrichten', 'Fragen'],
  'tr': <String>['sohbet', 'dosya', 'mesaj', 'soru'],
  'ru': <String>['чатов', 'файлов', 'сообщений', 'вопросов'],
  'hi': <String>['चैट', 'फ़ाइलें', 'संदेश', 'सवाल'],
  'ur': <String>['گفتگو', 'فائلیں', 'پیغامات', 'سوالات'],
  'id': <String>['obrolan', 'berkas', 'pesan', 'pertanyaan'],
};

final RegExp _countRe = RegExp(r'^(.*?)(\d+)\s*(محادثة|ملف|رسالة|سؤال)$');
final RegExp _leadingSymbols = RegExp(r'^[^\u0600-\u06FF]+');
final RegExp _spaces = RegExp(r'\s+');

/// Language currently selected in settings ('system' follows the phone).
String kLang = 'system';

String _systemLang() {
  final String l = PlatformDispatcher.instance.locale.languageCode;
  if (kLangCodes.contains(l) && l != 'system') return l;
  return 'en';
}

/// The language code actually in effect right now.
String currentLang() => kLang == 'system' ? _systemLang() : kLang;

bool isRtlLang(String code) => code == 'ar' || code == 'ur';

/// The app is right-to-left for Arabic and Urdu.
bool get isRtl => isRtlLang(currentLang());

String? _dynamic(String key, String code) {
  final RegExpMatch? m = _countRe.firstMatch(key);
  if (m != null) {
    final List<String>? u = _units[code];
    if (u != null) {
      final String unit = m.group(3)!;
      final int idx = unit == 'محادثة'
          ? 0
          : unit == 'ملف'
              ? 1
              : unit == 'رسالة'
                  ? 2
                  : 3;
      final String pre = m.group(1)!;
      final String preTr = pre.trim().isEmpty ? pre : '${tr(pre.trim())} ';
      return '$preTr${m.group(2)} ${u[idx]}';
    }
  }
  final int c = key.indexOf(':');
  if (c > 0 && c < key.length - 1) {
    final String head = key.substring(0, c).trim();
    final String h = tr(head);
    if (h != head) return '$h:${key.substring(c + 1)}';
  }
  final int d = key.indexOf(' — ');
  if (d > 0) {
    final String head = key.substring(0, d).trim();
    final String h = tr(head);
    if (h != head) return '$h — ${key.substring(d + 3)}';
  }
  return null;
}

String _column(String code, List<String> row) {
  final int idx = kColumns.indexOf(code);
  if (idx < 0 || idx >= row.length) return row[0];
  final String v = row[idx];
  return v.trim().isEmpty ? row[0] : v;
}

/// Translate an Arabic source string into the current app language.
String tr(String ar) {
  if (ar.isEmpty) return ar;
  final String code = currentLang();
  if (code == 'ar') return ar;

  String key = ar.trim();
  List<String>? row = kDict[key];
  if (row == null) {
    final String norm = key.replaceAll(_spaces, ' ').trim();
    row = kDict[norm];
    if (row != null) key = norm;
  }
  if (row == null) {
    // Counted phrases ("3 محادثة") and "prefix: …" patterns come first: the
    // symbol-stripping fallback below would otherwise eat the leading number
    // and translate the unit word alone.
    final String? dyn = _dynamic(key, code);
    if (dyn != null) return dyn;
    final String stripped = key.replaceFirst(_leadingSymbols, '').trim();
    if (stripped.isNotEmpty) row = kDict[stripped];
    if (row == null) return ar;
    final String pre = key.substring(0, key.length - stripped.length);
    return pre + _column(code, row);
  }
  return _column(code, row);
}
