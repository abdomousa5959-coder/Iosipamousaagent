import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

import 'device.dart';
import 'models.dart';
import 'prefs.dart';

class ApiException implements Exception {
  ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class LoginResult {
  bool ok = false;
  bool needPassword = false;
  bool ipLimit = false;
  String error = '';
  String user = '';
  String email = '';
  String jwt = '';
  String password = '';
  String deviceId = '';
  bool existing = false;
}

class Uploaded {
  Uploaded({required this.aid, required this.name, required this.mime, required this.size});
  final String aid;
  final String name;
  final String mime;
  final int size;
}

class FileItem {
  FileItem({required this.name, required this.aid});
  final String name;
  final String aid;
}

/// Everything that talks to the Mode Agent server lives here.
class Api {
  Api(this.prefs);

  final Prefs prefs;

  /// True when the last network call failed, so the UI can show an offline
  /// banner instead of pretending the server answered.
  bool lastCallFailed = false;

  static const String defaultServer = 'http://107.172.78.104';

  String get server {
    String s = prefs.str(Prefs.kServer, defaultServer).trim();
    if (s.isEmpty) s = defaultServer;
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  Future<void> setServer(String s) async {
    String v = s.trim();
    if (v.isEmpty) v = defaultServer;
    await prefs.setStr(Prefs.kServer, v);
  }

  String get jwt => prefs.str(Prefs.kJwt);
  String get password => prefs.str(Prefs.kPassword);
  String get email => prefs.str(Prefs.kEmail);
  String get user => prefs.str(Prefs.kUser);
  bool get loggedIn => jwt.isNotEmpty;

  Map<String, String> get _auth => jwt.isEmpty ? <String, String>{} : <String, String>{'Authorization': 'Bearer $jwt'};

  Future<String> deviceId() => DeviceKey.deviceId(prefs);

  HttpClient _newClient() {
    final HttpClient c = HttpClient();
    c.connectionTimeout = const Duration(seconds: 30);
    c.userAgent = 'ModeAgent-Flutter/1.0';
    return c;
  }

  Future<HttpClientResponse> _open(
    HttpClient client,
    String method,
    String url,
    String? body,
    Map<String, String>? headers,
    int timeoutSec,
  ) async {
    final HttpClientRequest req = await client.openUrl(method, Uri.parse(url));
    req.headers.set(HttpHeaders.acceptHeader, 'application/json, text/event-stream, */*');
    req.headers.set(HttpHeaders.userAgentHeader, 'ModeAgent-Flutter/1.0');
    headers?.forEach(req.headers.set);
    if (body != null) {
      final List<int> bytes = utf8.encode(body);
      req.headers.contentType = ContentType('application', 'json', charset: 'utf-8');
      req.contentLength = bytes.length;
      req.add(bytes);
    }
    return req.close().timeout(Duration(seconds: timeoutSec));
  }

  Future<String> _readBody(HttpClientResponse resp) async {
    try {
      return await resp.transform(utf8.decoder).join();
    } catch (_) {
      return '';
    }
  }

  /// POST a JSON body and decode the reply. Never throws on a non-2xx: the
  /// caller inspects the returned map, exactly like the original client did.
  Future<Map<String, dynamic>> postJson(
    String path,
    Map<String, dynamic> body, {
    Map<String, String>? headers,
    int timeoutSec = 90,
  }) async {
    final HttpClient client = _newClient();
    try {
      final HttpClientResponse resp = await _open(client, 'POST', '$server$path', jsonEncode(body), headers, timeoutSec);
      final String text = await _readBody(resp);
      lastCallFailed = false;
      return _decode(text);
    } catch (e) {
      lastCallFailed = true;
      return <String, dynamic>{'ok': false, 'error': '$e'};
    } finally {
      client.close(force: true);
    }
  }

  /// Call a REST-ish route through the server's /mode/api/call envelope.
  Future<Map<String, dynamic>> call(
    String method,
    String path, {
    Map<String, dynamic>? body,
    int timeoutSec = 90,
  }) async {
    final Map<String, dynamic> env = <String, dynamic>{
      'service': 'chat',
      'method': method,
      'path': path,
    };
    if (body != null) env['body'] = body;
    return postJson('/mode/api/call', env, headers: _auth, timeoutSec: timeoutSec);
  }

  Map<String, dynamic> _decode(String text) {
    if (text.trim().isEmpty) return <String, dynamic>{};
    try {
      final dynamic d = jsonDecode(text);
      if (d is Map<String, dynamic>) return d;
      return <String, dynamic>{'data': d};
    } catch (_) {
      return <String, dynamic>{
        'ok': false,
        'error': text.length > 200 ? text.substring(0, 200) : text,
      };
    }
  }

  // ---------------------------------------------------------------------------
  // Account
  // ---------------------------------------------------------------------------

  Future<LoginResult> login(String pw) async {
    final LoginResult r = LoginResult();
    final String p = pw.trim();
    if (p.isEmpty) {
      r.needPassword = true;
      r.error = 'اكتب الباسورد بتاعك عشان تدخل';
      return r;
    }
    if (p.length < 4) {
      r.error = 'الباسورد لازم يكون 4 حروف على الأقل';
      return r;
    }
    try {
      final String dev = await deviceId();
      final Map<String, dynamic> body = <String, dynamic>{'password': p, 'device': dev};
      final String? full = await DeviceKey.fullFingerprint();
      if (full != null && full != dev) body['device_full'] = full;

      Map<String, dynamic> d = await postJson('/accounts/api/signup', body, timeoutSec: 180);

      if (d['ok'] != true && d['code'] == 'ip_limit') {
        final Map<String, dynamic> d2 = await postJson(
          '/accounts/api/restore',
          <String, dynamic>{'password': p},
          timeoutSec: 380,
        );
        if (d2['ok'] == true) {
          d = d2;
        } else {
          r.ipLimit = true;
          r.error = (d2['error'] as String?) ?? 'الشبكة دي وصلت حد الحسابات الجديدة';
          return r;
        }
      }
      if (d['ok'] != true) {
        r.error = (d['error'] as String?) ?? 'الحساب مش متاح';
        return r;
      }
      final Map<String, dynamic> acc = (d['account'] as Map<String, dynamic>?) ?? <String, dynamic>{};
      final String tok = ((acc['jwt'] as String?) ?? '').trim();
      if (tok.isEmpty) {
        r.error = 'السيرفر رجّع حساب من غير توكن';
        return r;
      }
      await prefs.setStr(Prefs.kJwt, tok);
      await prefs.setStr(Prefs.kSession, (acc['session_token'] as String?) ?? '');
      await prefs.setStr(Prefs.kEmail, (acc['email'] as String?) ?? '');
      await prefs.setStr(Prefs.kUser, (acc['user'] as String?) ?? '');
      await prefs.setStr(Prefs.kPassword, p);
      r.ok = true;
      r.user = (acc['user'] as String?) ?? '';
      r.email = (acc['email'] as String?) ?? '';
      r.jwt = tok;
      r.password = p;
      r.existing = d['existing'] == true;
    } catch (e) {
      lastCallFailed = true;
      r.error = '$e';
    }
    return r;
  }

  Future<LoginResult> restoreByDevice() async {
    final LoginResult r = LoginResult();
    try {
      final String dev = await deviceId();
      r.deviceId = dev;
      final Map<String, dynamic> body = <String, dynamic>{'device': dev};
      final String? full = await DeviceKey.fullFingerprint();
      if (full != null && full != dev) body['device_full'] = full;
      final Map<String, dynamic> d = await postJson('/accounts/api/restore-device', body, timeoutSec: 380);
      if (d['ok'] != true) {
        r.error = (d['error'] as String?) ?? 'الجهاز ده مش مربوط بأي حساب';
        return r;
      }
      final Map<String, dynamic> acc = (d['account'] as Map<String, dynamic>?) ?? <String, dynamic>{};
      final String pw = (acc['password'] as String?) ?? '';
      await prefs.setStr(Prefs.kJwt, (acc['jwt'] as String?) ?? '');
      await prefs.setStr(Prefs.kSession, (acc['session_token'] as String?) ?? '');
      await prefs.setStr(Prefs.kEmail, (acc['email'] as String?) ?? '');
      await prefs.setStr(Prefs.kUser, (acc['user'] as String?) ?? '');
      await prefs.setStr(Prefs.kPassword, pw);
      r.ok = true;
      r.user = (acc['user'] as String?) ?? '';
      r.email = (acc['email'] as String?) ?? '';
      r.jwt = (acc['jwt'] as String?) ?? '';
      r.password = pw;
    } catch (e) {
      r.error = '$e';
    }
    return r;
  }

  Future<LoginResult> restoreAccount(String pw) async {
    final LoginResult r = LoginResult();
    final String p = pw.trim();
    if (p.isEmpty) {
      r.needPassword = true;
      r.error = 'اكتب الباسورد الأول';
      return r;
    }
    try {
      final Map<String, dynamic> d = await postJson(
        '/accounts/api/restore',
        <String, dynamic>{'password': p},
        timeoutSec: 380,
      );
      if (d['ok'] != true) {
        r.error = (d['error'] as String?) ?? 'الاستعادة فشلت';
        return r;
      }
      final Map<String, dynamic> acc = (d['account'] as Map<String, dynamic>?) ?? <String, dynamic>{};
      await prefs.setStr(Prefs.kJwt, (acc['jwt'] as String?) ?? '');
      await prefs.setStr(Prefs.kSession, (acc['session_token'] as String?) ?? '');
      await prefs.setStr(Prefs.kEmail, (acc['email'] as String?) ?? '');
      await prefs.setStr(Prefs.kUser, (acc['user'] as String?) ?? '');
      await prefs.setStr(Prefs.kPassword, p);
      r.ok = true;
      r.user = (acc['user'] as String?) ?? '';
      r.email = (acc['email'] as String?) ?? '';
      r.jwt = (acc['jwt'] as String?) ?? '';
      r.password = p;
    } catch (e) {
      r.error = '$e';
    }
    return r;
  }

  Future<void> logout() async {
    await prefs.remove(Prefs.kJwt);
    await prefs.remove(Prefs.kSession);
    await prefs.remove(Prefs.kEmail);
    await prefs.remove(Prefs.kUser);
  }

  // ---------------------------------------------------------------------------
  // Conversations
  // ---------------------------------------------------------------------------

  Future<List<Conv>> listConversations() async {
    final List<Conv> out = <Conv>[];
    String cursor = '';
    try {
      for (int page = 0; page < 20; page++) {
        String path = '/v1/conversations?limit=50';
        if (cursor.isNotEmpty) path += '&cursor=${Uri.encodeComponent(cursor)}';
        final Map<String, dynamic> d = await call('GET', path);
        final Map<String, dynamic>? data = d['data'] as Map<String, dynamic>?;
        if (data == null) break;
        final List<dynamic>? arr = data['data'] as List<dynamic>?;
        if (arr == null) break;
        for (final dynamic it in arr) {
          if (it is! Map<String, dynamic>) continue;
          final Conv c = Conv(
            id: (it['id'] ?? '') as String,
            title: (it['title'] ?? '') as String,
            pinned: it['pinned'] == true,
            created: parseTs((it['createdAt'] ?? '') as String),
            updated: parseTs((it['lastActiveAt'] ?? '') as String),
          );
          if (c.id.isEmpty) continue;
          if (c.updated == 0) c.updated = c.created;
          out.add(c);
        }
        final bool more = data['hasMore'] == true;
        cursor = (data['nextCursor'] as String?) ?? '';
        if (!more || cursor.isEmpty) break;
      }
    } catch (_) {}
    return out;
  }

  Future<String> newConversation() async {
    try {
      final Map<String, dynamic> d = await call('POST', '/v1/conversations', body: <String, dynamic>{});
      final Map<String, dynamic>? data = d['data'] as Map<String, dynamic>?;
      if (data == null) return '';
      return (data['id'] as String?) ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<List<dynamic>> conversationMessages(String cid) async {
    try {
      final Map<String, dynamic> d = await call(
        'GET',
        '/v1/conversations/$cid/messages?limit=200',
        timeoutSec: 120,
      );
      final Map<String, dynamic>? data = d['data'] as Map<String, dynamic>?;
      if (data == null) return <dynamic>[];
      final List<dynamic>? arr =
          (data['data'] as List<dynamic>?) ?? (data['messages'] as List<dynamic>?);
      return arr ?? <dynamic>[];
    } catch (_) {
      return <dynamic>[];
    }
  }

  Future<String> activeResponseId(String cid) async {
    try {
      final Map<String, dynamic> d = await postJson(
        '/mode/api/conversations/get',
        <String, dynamic>{'conversation_id': cid},
        headers: _auth,
      );
      final Map<String, dynamic>? data = d['data'] as Map<String, dynamic>?;
      if (data == null) return '';
      final String rid = ((data['activeResponseId'] as String?) ?? (data['active_response_id'] as String?) ?? '');
      return rid;
    } catch (_) {
      return '';
    }
  }

  Future<Map<String, dynamic>?> response(String cid, String rid) async {
    try {
      final Map<String, dynamic> d =
          await call('GET', '/v1/conversations/$cid/responses/$rid');
      final Map<String, dynamic>? data = d['data'] as Map<String, dynamic>?;
      return data ?? d;
    } catch (_) {
      return null;
    }
  }

  static List<dynamic> assistantParts(Map<String, dynamic>? resp) {
    if (resp == null) return <dynamic>[];
    final List<dynamic>? direct = resp['parts'] as List<dynamic>?;
    if (direct != null) return direct;
    final List<dynamic>? outArr = resp['output'] as List<dynamic>?;
    if (outArr == null) return <dynamic>[];
    List<dynamic> out = <dynamic>[];
    for (final dynamic blk in outArr) {
      if (blk is! Map<String, dynamic>) continue;
      if (blk['role'] != 'assistant') continue;
      final List<dynamic>? ps = blk['parts'] as List<dynamic>?;
      if (ps != null) out = ps;
    }
    return out;
  }

  Future<bool> clarify(String cid, String rid, String action, Map<String, dynamic>? answers) async {
    try {
      final Map<String, dynamic> body = <String, dynamic>{
        'requestId': rid,
        'action': action.isEmpty ? 'answer' : action,
      };
      if (answers != null) body['answers'] = answers;
      final Map<String, dynamic> d =
          await call('POST', '/v1/conversations/$cid/clarify', body: body);
      if (d.containsKey('ok') && d['ok'] != true) return false;
      if (d.containsKey('error')) return false;
      return true;
    } catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // Streaming
  // ---------------------------------------------------------------------------

  Map<String, dynamic> _responseEnvelope(String cid, List<Map<String, dynamic>> parts) {
    return <String, dynamic>{
      'service': 'chat',
      'method': 'POST',
      'path': '/v1/responses',
      'body': <String, dynamic>{
        'id': cid,
        'message': <String, dynamic>{
          'id': _uuid(),
          'role': 'user',
          'parts': parts,
        },
      },
      'stream': true,
    };
  }

  /// Server-sent events for a reply. Cancel by cancelling the subscription or
  /// by breaking out of the `await for`.
  Stream<String> sendStream(String cid, String text) {
    return _stream(_responseEnvelope(cid, <Map<String, dynamic>>[
      <String, dynamic>{'type': 'text', 'text': text},
    ]));
  }

  Stream<String> sendStreamParts(String cid, List<Map<String, dynamic>> parts) {
    return _stream(_responseEnvelope(cid, parts));
  }

  Stream<String> _stream(Map<String, dynamic> env) async* {
    final HttpClient client = _newClient();
    try {
      final HttpClientRequest req = await client.openUrl('POST', Uri.parse('$server/mode/api/call'));
      req.headers.set(HttpHeaders.acceptHeader, 'text/event-stream');
      req.headers.set(HttpHeaders.userAgentHeader, 'ModeAgent-Flutter/1.0');
      req.headers.set('Authorization', 'Bearer $jwt');
      final List<int> bytes = utf8.encode(jsonEncode(env));
      req.headers.contentType = ContentType('application', 'json', charset: 'utf-8');
      req.contentLength = bytes.length;
      req.add(bytes);
      final HttpClientResponse resp = await req.close().timeout(const Duration(seconds: 180));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        final String err = await _readBody(resp);
        throw ApiException(
          'HTTP ${resp.statusCode}: ${err.length > 200 ? err.substring(0, 200) : err}',
        );
      }
      await for (final String line
          in resp.transform(utf8.decoder).transform(const LineSplitter())) {
        yield line;
      }
    } finally {
      client.close(force: true);
    }
  }

  // ---------------------------------------------------------------------------
  // Files
  // ---------------------------------------------------------------------------

  String fileUrl(String cid, String aid) => '$server/d/$cid/$aid';

  Future<List<FileItem>> files(String cid) async {
    try {
      final Map<String, dynamic> d = await postJson(
        '/mode/api/files/list',
        <String, dynamic>{'conversation_id': cid},
        headers: _auth,
        timeoutSec: 60,
      );
      List<dynamic>? arr = d['files'] as List<dynamic>?;
      if (arr == null) {
        final Map<String, dynamic>? data = d['data'] as Map<String, dynamic>?;
        arr = data?['files'] as List<dynamic>?;
      }
      if (arr == null) return <FileItem>[];
      return arr.whereType<Map<String, dynamic>>().map((Map<String, dynamic> o) {
        return FileItem(
          name: (o['filename'] as String?) ?? (o['name'] as String?) ?? '',
          aid: (o['artifactId'] as String?) ?? (o['id'] as String?) ?? '',
        );
      }).toList();
    } catch (_) {
      return <FileItem>[];
    }
  }

  Future<String> fileId(String cid, String name) async {
    final List<FileItem> list = await files(cid);
    for (final FileItem f in list) {
      if (f.name == name) return f.aid;
    }
    for (final FileItem f in list) {
      if (f.name.isNotEmpty && (f.name.contains(name) || name.contains(f.name))) return f.aid;
    }
    return '';
  }

  Future<Uploaded?> uploadFile(
    String cid,
    String name,
    String mime,
    List<int> data, {
    void Function(int done, int total)? onProgress,
  }) async {
    try {
      final Map<String, dynamic> d1 = await call(
        'POST',
        '/v1/artifacts/upload-url',
        body: <String, dynamic>{
          'conversationId': cid,
          'filename': name,
          'mimeType': mime,
          'sizeBytes': data.length,
        },
        timeoutSec: 180,
      );
      final Map<String, dynamic>? d = d1['data'] as Map<String, dynamic>?;
      if (d == null) return null;
      String url = (d['uploadUrl'] as String?) ?? '';
      final String aid = (d['artifactId'] as String?) ?? '';
      final String storage = (d['storagePath'] as String?) ?? '';
      if (url.isEmpty) return null;
      if (url.startsWith('/')) url = '$server$url';

      bool put = await _put(url, data, mime, onProgress);
      if (!put) put = await _put(url, data, 'application/octet-stream', null);
      if (!put) return null;

      final Map<String, dynamic> d3 = await call(
        'POST',
        '/v1/artifacts/commit',
        body: <String, dynamic>{
          'conversationId': cid,
          'artifactId': aid,
          'storagePath': storage,
          'filename': name,
          'mimeType': mime,
          'sizeBytes': data.length,
          'sha256Hex': sha256.convert(data).toString(),
        },
        timeoutSec: 180,
      );
      final Map<String, dynamic>? d3d = d3['data'] as Map<String, dynamic>?;
      String finalAid = (d3d?['artifactId'] as String?) ?? '';
      if (finalAid.isEmpty) finalAid = aid;
      if (finalAid.isEmpty) return null;
      return Uploaded(aid: finalAid, name: name, mime: mime, size: data.length);
    } catch (_) {
      return null;
    }
  }

  Future<bool> _put(String url, List<int> data, String mime, void Function(int, int)? onProgress) async {
    final HttpClient client = _newClient();
    try {
      final HttpClientRequest req = await client.putUrl(Uri.parse(url));
      req.headers.contentType = ContentType.parse(mime);
      req.contentLength = data.length;
      const int chunk = 32768;
      int off = 0;
      while (off < data.length) {
        final int n = math.min(chunk, data.length - off);
        req.add(data.sublist(off, off + n));
        off += n;
        onProgress?.call(off, data.length);
      }
      final HttpClientResponse resp = await req.close().timeout(const Duration(seconds: 600));
      await _readBody(resp);
      return resp.statusCode >= 200 && resp.statusCode < 300;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  Future<Directory> _downloadDir(bool apk) async {
    Directory? base;
    try {
      base = await getExternalStorageDirectory();
    } catch (_) {}
    base ??= await getApplicationDocumentsDirectory();
    final Directory dir = Directory('${base.path}/${apk ? 'apk' : 'downloads'}');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<File?> downloadTo(
    String url,
    String name, {
    void Function(int done, int total)? onProgress,
  }) async {
    final HttpClient client = _newClient();
    try {
      final Directory dir = await _downloadDir(name.toLowerCase().endsWith('.apk'));
      final File out = File('${dir.path}/$name');
      if (await out.exists()) await out.delete();

      final HttpClientRequest req = await client.getUrl(Uri.parse(url));
      req.headers.set(HttpHeaders.userAgentHeader, 'ModeAgent/5');
      final HttpClientResponse resp = await req.close().timeout(const Duration(seconds: 60));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        lastCallFailed = true;
        return null;
      }
      final String ctype = resp.headers.contentType?.mimeType.toLowerCase() ?? '';
      final int total = resp.contentLength;
      if (ctype.contains('text/html') && total > 0 && total < 20000) return null;

      final IOSink sink = out.openWrite();
      int done = 0;
      int lastPct = -1;
      await for (final List<int> chunk in resp) {
        sink.add(chunk);
        done += chunk.length;
        if (onProgress != null) {
          final int pct = total > 0 ? (done * 100 ~/ total) : -1;
          if (pct != lastPct) {
            lastPct = pct;
            onProgress(done, total);
          }
        }
      }
      await sink.flush();
      await sink.close();
      if (await out.exists() && await out.length() > 0) {
        lastCallFailed = false;
        return out;
      }
      return null;
    } catch (_) {
      lastCallFailed = true;
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static int parseTs(String iso) {
    if (iso.isEmpty) return 0;
    try {
      return DateTime.parse(iso).millisecondsSinceEpoch;
    } catch (_) {
      return 0;
    }
  }

  static String _uuid() {
    final math.Random r = math.Random.secure();
    String hex(int n) => List<String>.generate(
          n,
          (_) => r.nextInt(16).toRadixString(16),
        ).join();
    return '${hex(8)}-${hex(4)}-4${hex(3)}-a${hex(3)}-${hex(12)}';
  }
}
