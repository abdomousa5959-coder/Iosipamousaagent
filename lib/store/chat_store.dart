import '../models.dart';

/// A file that belongs to a conversation, with its on-device copy when it has
/// been downloaded.
class StoredFile {
  StoredFile({
    required this.cid,
    required this.name,
    this.aid = '',
    this.size = 0,
    this.localPath = '',
    this.savedAt = 0,
    this.convTitle = '',
  });

  final String cid;
  final String name;
  String aid;
  int size;
  String localPath;
  int savedAt;
  String convTitle;

  bool get downloaded => localPath.isNotEmpty;
}

/// Everything the app needs to keep on the device: conversations, their
/// messages (including the ones still waiting to be sent) and the files that
/// have been downloaded.
abstract class ChatStore {
  Future<void> open();

  // Conversations.
  Future<List<Conv>> loadConversations();
  Future<void> upsertConversations(List<Conv> convs);
  Future<void> deleteConversation(String id);

  // Messages, in insertion order per conversation.
  Future<List<Msg>> loadMessages(String cid);
  Future<void> replaceMessages(String cid, List<Msg> list);
  Future<void> appendMessage(String cid, Msg msg);
  Future<void> updateMessage(String cid, Msg msg);
  Future<void> setMessageStatus(String cid, int ts, String status);

  /// Messages the user wrote that have not reached the server yet.
  Future<List<({String cid, Msg msg})>> pendingMessages();

  // Deleted conversations, so a sync does not bring them back.
  Future<List<String>> deletedIds();
  Future<void> markDeleted(String id);
  Future<void> clearDeleted();

  // Files.
  Future<List<StoredFile>> loadFiles();
  Future<void> recordFile(StoredFile file);
  Future<StoredFile?> fileBy(String cid, String name);

  /// Names of every file we know about for a conversation.
  Future<List<String>> fileNames(String cid);
}
