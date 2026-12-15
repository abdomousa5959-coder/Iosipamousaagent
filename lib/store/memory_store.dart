import '../models.dart';
import 'chat_store.dart';

/// In-memory implementation used by the widget tests so the screens can be
/// rendered without the SQLite plugin.
class MemoryChatStore implements ChatStore {
  final Map<String, Conv> _convs = <String, Conv>{};
  final Map<String, List<Msg>> _msgs = <String, List<Msg>>{};
  final Map<String, StoredFile> _files = <String, StoredFile>{};
  List<String> _deleted = <String>[];

  @override
  Future<void> open() async {}

  @override
  Future<List<Conv>> loadConversations() async {
    final List<Conv> out = _convs.values.toList();
    out.sort((Conv a, Conv b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updated.compareTo(a.updated);
    });
    for (final Conv c in out) {
      c.files = await fileNames(c.id);
    }
    return out;
  }

  @override
  Future<void> upsertConversations(List<Conv> convs) async {
    for (final Conv c in convs) {
      _convs[c.id] = c;
    }
  }

  @override
  Future<void> deleteConversation(String id) async {
    _convs.remove(id);
    _msgs.remove(id);
  }

  @override
  Future<List<Msg>> loadMessages(String cid) async =>
      List<Msg>.of(_msgs[cid] ?? <Msg>[]);

  @override
  Future<void> replaceMessages(String cid, List<Msg> list) async {
    _msgs[cid] = List<Msg>.of(list);
  }

  @override
  Future<void> appendMessage(String cid, Msg msg) async {
    (_msgs[cid] ??= <Msg>[]).add(msg);
  }

  @override
  Future<void> updateMessage(String cid, Msg msg) async {
    final List<Msg> list = _msgs[cid] ?? <Msg>[];
    for (int i = 0; i < list.length; i++) {
      if (list[i].ts == msg.ts && list[i].t == msg.t) list[i] = msg;
    }
  }

  @override
  Future<void> setMessageStatus(String cid, int ts, String status) async {
    for (final Msg m in _msgs[cid] ?? <Msg>[]) {
      if (m.ts == ts) m.status = status;
    }
  }

  @override
  Future<List<({String cid, Msg msg})>> pendingMessages() async {
    final List<({String cid, Msg msg})> out = <({String cid, Msg msg})>[];
    _msgs.forEach((String cid, List<Msg> list) {
      for (final Msg m in list) {
        if (m.status == MsgStatus.pending || m.status == MsgStatus.failed) {
          out.add((cid: cid, msg: m));
        }
      }
    });
    return out;
  }

  @override
  Future<List<String>> deletedIds() async => List<String>.of(_deleted);

  @override
  Future<void> markDeleted(String id) async {
    if (!_deleted.contains(id)) _deleted.add(id);
  }

  @override
  Future<void> clearDeleted() async => _deleted = <String>[];

  @override
  Future<List<StoredFile>> loadFiles() async {
    final List<StoredFile> out = _files.values.toList();
    out.sort((StoredFile a, StoredFile b) => b.savedAt.compareTo(a.savedAt));
    for (final StoredFile f in out) {
      f.convTitle = _convs[f.cid]?.title ?? '';
    }
    return out;
  }

  @override
  Future<void> recordFile(StoredFile file) async {
    _files['${file.cid}|${file.name}'] = file;
  }

  @override
  Future<StoredFile?> fileBy(String cid, String name) async => _files['$cid|$name'];

  @override
  Future<List<String>> fileNames(String cid) async {
    final List<String> out = <String>[];
    for (final StoredFile f in _files.values) {
      if (f.cid == cid) out.add(f.name);
    }
    return out;
  }
}
