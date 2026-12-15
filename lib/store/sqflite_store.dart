import 'dart:async';
import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../models.dart';
import 'chat_store.dart';

/// SQLite-backed cache. Conversations, messages and file records live here so
/// the app opens with content even with no network.
class SqliteChatStore implements ChatStore {
  Database? _db;

  @override
  Future<void> open() async {
    if (_db != null) return;
    final String dir = await getDatabasesPath();
    _db = await openDatabase(
      '$dir/mousa_agent.db',
      version: 1,
      onCreate: (Database db, int version) async {
        final Batch b = db.batch();
        b.execute('''
          CREATE TABLE convs(
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL DEFAULT '',
            snippet TEXT NOT NULL DEFAULT '',
            created INTEGER NOT NULL DEFAULT 0,
            updated INTEGER NOT NULL DEFAULT 0,
            pinned INTEGER NOT NULL DEFAULT 0,
            msg_count INTEGER NOT NULL DEFAULT 0,
            synced_at INTEGER NOT NULL DEFAULT 0
          )''');
        b.execute('''
          CREATE TABLE msgs(
            rowid INTEGER PRIMARY KEY AUTOINCREMENT,
            cid TEXT NOT NULL,
            t TEXT NOT NULL,
            text TEXT NOT NULL DEFAULT '',
            tool_name TEXT NOT NULL DEFAULT '',
            state TEXT NOT NULL DEFAULT '',
            ts INTEGER NOT NULL DEFAULT 0,
            file_aid TEXT NOT NULL DEFAULT '',
            file_cid TEXT NOT NULL DEFAULT '',
            file_name TEXT NOT NULL DEFAULT '',
            file_size INTEGER NOT NULL DEFAULT 0,
            clarify_req TEXT NOT NULL DEFAULT '',
            clarify_qs TEXT,
            clarify_ans TEXT,
            clarify_sent INTEGER NOT NULL DEFAULT 0,
            clarify_declined INTEGER NOT NULL DEFAULT 0,
            status TEXT NOT NULL DEFAULT 'sent'
          )''');
        b.execute('CREATE INDEX msgs_cid ON msgs(cid, rowid)');
        b.execute('''
          CREATE TABLE files(
            cid TEXT NOT NULL,
            name TEXT NOT NULL,
            aid TEXT NOT NULL DEFAULT '',
            size INTEGER NOT NULL DEFAULT 0,
            local_path TEXT NOT NULL DEFAULT '',
            saved_at INTEGER NOT NULL DEFAULT 0,
            PRIMARY KEY(cid, name)
          )''');
        b.execute('CREATE TABLE meta(k TEXT PRIMARY KEY, v TEXT)');
        await b.commit();
      },
    );
  }

  Database get db {
    final Database? d = _db;
    if (d == null) throw StateError('store not open');
    return d;
  }

  @override
  Future<List<Conv>> loadConversations() async {
    final List<Map<String, Object?>> rows =
        await db.query('convs', orderBy: 'pinned DESC, updated DESC');
    final List<Conv> out = <Conv>[];
    for (final Map<String, Object?> r in rows) {
      final String id = (r['id'] ?? '') as String;
      if (id.isEmpty) continue;
      out.add(Conv(
        id: id,
        title: (r['title'] ?? '') as String,
        snippet: (r['snippet'] ?? '') as String,
        created: (r['created'] as int?) ?? 0,
        updated: (r['updated'] as int?) ?? 0,
        pinned: ((r['pinned'] as int?) ?? 0) == 1,
        msgCount: (r['msg_count'] as int?) ?? 0,
        files: await fileNames(id),
      ));
    }
    return out;
  }

  @override
  Future<void> upsertConversations(List<Conv> convs) async {
    final Batch b = db.batch();
    for (final Conv c in convs) {
      b.insert(
        'convs',
        <String, Object?>{
          'id': c.id,
          'title': c.title,
          'snippet': c.snippet,
          'created': c.created,
          'updated': c.updated,
          'pinned': c.pinned ? 1 : 0,
          'msg_count': c.msgCount,
          'synced_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await b.commit();
  }

  @override
  Future<void> deleteConversation(String id) async {
    await db.delete('convs', where: 'id = ?', whereArgs: <Object?>[id]);
    await db.delete('msgs', where: 'cid = ?', whereArgs: <Object?>[id]);
  }

  @override
  Future<List<Msg>> loadMessages(String cid) async {
    final List<Map<String, Object?>> rows =
        await db.query('msgs', where: 'cid = ?', whereArgs: <Object?>[cid], orderBy: 'rowid ASC');
    return rows.map(_msgFromRow).toList();
  }

  Msg _msgFromRow(Map<String, Object?> r) {
    final String? qs = r['clarify_qs'] as String?;
    final String? ans = r['clarify_ans'] as String?;
    return Msg(
      t: (r['t'] ?? MsgType.note) as String,
      text: (r['text'] ?? '') as String,
      toolName: (r['tool_name'] ?? '') as String,
      state: (r['state'] ?? '') as String,
      ts: (r['ts'] as int?) ?? 0,
      fileAid: (r['file_aid'] ?? '') as String,
      fileCid: (r['file_cid'] ?? '') as String,
      fileName: (r['file_name'] ?? '') as String,
      fileSize: (r['file_size'] as int?) ?? 0,
      clarifyReqId: (r['clarify_req'] ?? '') as String,
      clarifyQs: qs == null || qs.isEmpty ? null : jsonDecode(qs) as Map<String, dynamic>,
      clarifyAnswers: ans == null || ans.isEmpty
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(jsonDecode(ans) as Map<dynamic, dynamic>),
      clarifySent: ((r['clarify_sent'] as int?) ?? 0) == 1,
      clarifyDeclined: ((r['clarify_declined'] as int?) ?? 0) == 1,
      status: (r['status'] ?? MsgStatus.sent) as String,
    );
  }

  Map<String, Object?> _msgToRow(String cid, Msg m) => <String, Object?>{
        'cid': cid,
        't': m.t,
        'text': m.text,
        'tool_name': m.toolName,
        'state': m.state,
        'ts': m.ts,
        'file_aid': m.fileAid,
        'file_cid': m.fileCid,
        'file_name': m.fileName,
        'file_size': m.fileSize,
        'clarify_req': m.clarifyReqId,
        'clarify_qs': m.clarifyQs == null ? null : jsonEncode(m.clarifyQs),
        'clarify_ans': jsonEncode(m.clarifyAnswers),
        'clarify_sent': m.clarifySent ? 1 : 0,
        'clarify_declined': m.clarifyDeclined ? 1 : 0,
        'status': m.status,
      };

  @override
  Future<void> replaceMessages(String cid, List<Msg> list) async {
    await db.transaction((Transaction txn) async {
      await txn.delete('msgs', where: 'cid = ?', whereArgs: <Object?>[cid]);
      final Batch b = txn.batch();
      for (final Msg m in list) {
        b.insert('msgs', _msgToRow(cid, m));
      }
      await b.commit(noResult: true);
    });
  }

  @override
  Future<void> appendMessage(String cid, Msg msg) async {
    await db.insert('msgs', _msgToRow(cid, msg));
  }

  @override
  Future<void> updateMessage(String cid, Msg msg) async {
    await db.update(
      'msgs',
      _msgToRow(cid, msg),
      where: 'cid = ? AND ts = ? AND t = ?',
      whereArgs: <Object?>[cid, msg.ts, msg.t],
    );
  }

  @override
  Future<void> setMessageStatus(String cid, int ts, String status) async {
    await db.update(
      'msgs',
      <String, Object?>{'status': status},
      where: 'cid = ? AND ts = ?',
      whereArgs: <Object?>[cid, ts],
    );
  }

  @override
  Future<List<({String cid, Msg msg})>> pendingMessages() async {
    final List<Map<String, Object?>> rows = await db.query(
      'msgs',
      where: 'status IN (?, ?)',
      whereArgs: <Object?>[MsgStatus.pending, MsgStatus.failed],
      orderBy: 'rowid ASC',
    );
    return rows
        .map((Map<String, Object?> r) => (cid: (r['cid'] ?? '') as String, msg: _msgFromRow(r)))
        .where((({String cid, Msg msg}) e) => e.cid.isNotEmpty)
        .toList();
  }

  Future<List<String>> _metaList(String key) async {
    final List<Map<String, Object?>> rows =
        await db.query('meta', where: 'k = ?', whereArgs: <Object?>[key]);
    if (rows.isEmpty) return <String>[];
    final String raw = (rows.first['v'] ?? '[]') as String;
    try {
      return (jsonDecode(raw) as List<dynamic>).map((dynamic e) => e.toString()).toList();
    } catch (_) {
      return <String>[];
    }
  }

  Future<void> _setMetaList(String key, List<String> value) async {
    await db.insert(
      'meta',
      <String, Object?>{'k': key, 'v': jsonEncode(value)},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<List<String>> deletedIds() => _metaList('deleted');

  @override
  Future<void> markDeleted(String id) async {
    final List<String> l = await deletedIds();
    if (l.contains(id)) return;
    l.add(id);
    await _setMetaList('deleted', l.length > 500 ? l.sublist(l.length - 500) : l);
  }

  @override
  Future<void> clearDeleted() => _setMetaList('deleted', <String>[]);

  @override
  Future<List<StoredFile>> loadFiles() async {
    final List<Map<String, Object?>> rows =
        await db.rawQuery('''
          SELECT f.cid, f.name, f.aid, f.size, f.local_path, f.saved_at, c.title AS title
          FROM files f LEFT JOIN convs c ON c.id = f.cid
          ORDER BY f.saved_at DESC, f.name ASC''');
    return rows.map((Map<String, Object?> r) {
      return StoredFile(
        cid: (r['cid'] ?? '') as String,
        name: (r['name'] ?? '') as String,
        aid: (r['aid'] ?? '') as String,
        size: (r['size'] as int?) ?? 0,
        localPath: (r['local_path'] ?? '') as String,
        savedAt: (r['saved_at'] as int?) ?? 0,
        convTitle: (r['title'] ?? '') as String,
      );
    }).toList();
  }

  @override
  Future<void> recordFile(StoredFile file) async {
    await db.insert(
      'files',
      <String, Object?>{
        'cid': file.cid,
        'name': file.name,
        'aid': file.aid,
        'size': file.size,
        'local_path': file.localPath,
        'saved_at': file.savedAt == 0 ? DateTime.now().millisecondsSinceEpoch : file.savedAt,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<StoredFile?> fileBy(String cid, String name) async {
    final List<Map<String, Object?>> rows = await db.query(
      'files',
      where: 'cid = ? AND name = ?',
      whereArgs: <Object?>[cid, name],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final Map<String, Object?> r = rows.first;
    return StoredFile(
      cid: (r['cid'] ?? '') as String,
      name: (r['name'] ?? '') as String,
      aid: (r['aid'] ?? '') as String,
      size: (r['size'] as int?) ?? 0,
      localPath: (r['local_path'] ?? '') as String,
      savedAt: (r['saved_at'] as int?) ?? 0,
    );
  }

  @override
  Future<List<String>> fileNames(String cid) async {
    final List<Map<String, Object?>> rows = await db.query(
      'files',
      columns: <String>['name'],
      where: 'cid = ?',
      whereArgs: <Object?>[cid],
      orderBy: 'saved_at ASC',
    );
    return rows.map((Map<String, Object?> r) => (r['name'] ?? '') as String).toList();
  }
}
