// Data types shared by the whole app.

class Conv {
  Conv({
    this.id = '',
    this.title = '',
    this.snippet = '',
    this.created = 0,
    this.updated = 0,
    this.pinned = false,
    this.msgCount = 0,
    this.unread = false,
    List<String>? files,
  }) : files = files ?? <String>[];

  String id;
  String title;
  String snippet;
  int created;
  int updated;
  bool pinned;
  int msgCount;
  bool unread;
  List<String> files;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'snippet': snippet,
        'created': created,
        'updated': updated,
        'pinned': pinned,
        'msgCount': msgCount,
        'files': files,
      };

  static Conv fromJson(Map<String, dynamic> o) => Conv(
        id: (o['id'] ?? '') as String,
        title: (o['title'] ?? '') as String,
        snippet: (o['snippet'] ?? '') as String,
        created: _asInt(o['created']),
        updated: _asInt(o['updated']),
        pinned: o['pinned'] == true,
        msgCount: _asInt(o['msgCount']),
        files: (o['files'] as List<dynamic>? ?? <dynamic>[])
            .map((dynamic e) => e.toString())
            .toList(),
      );

  bool get hasApk => files.any((String f) => f.toLowerCase().endsWith('.apk'));
}

/// Delivery states for the local outbox.
class MsgStatus {
  static const String sent = 'sent';
  static const String pending = 'pending';
  static const String failed = 'failed';
}

/// Message kinds, mirroring the original client's seven row types.
class MsgType {
  static const String user = 'user';
  static const String ai = 'ai';
  static const String note = 'note';
  static const String tool = 'tool';
  static const String reason = 'reason';
  static const String clarify = 'clarify';
  static const String file = 'file';
}

class Msg {
  Msg({
    this.t = MsgType.note,
    this.text = '',
    this.toolName = '',
    this.state = '',
    this.toolId = '',
    this.fileAid = '',
    this.fileCid = '',
    this.fileName = '',
    this.fileSize = 0,
    this.expanded = false,
    int? ts,
    this.clarifyReqId = '',
    this.clarifyQs,
    Map<String, dynamic>? clarifyAnswers,
    this.clarifySent = false,
    this.clarifyDeclined = false,
    this.status = MsgStatus.sent,
  })  : ts = ts ?? DateTime.now().millisecondsSinceEpoch,
        clarifyAnswers = clarifyAnswers ?? <String, dynamic>{};

  String t;
  String text;
  String toolName;
  String state;
  String toolId;
  String fileAid;
  String fileCid;
  String fileName;
  int fileSize;
  bool expanded;
  int ts;

  // Clarify card state.
  String clarifyReqId;
  Map<String, dynamic>? clarifyQs;
  Map<String, dynamic> clarifyAnswers;
  bool clarifySent;
  bool clarifyDeclined;

  /// Delivery state for messages that still have to reach the server.
  String status;

  bool get isEmptyAi => t == MsgType.ai && text.trim().isEmpty;

  bool get hasFileLink => fileAid.isNotEmpty;

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> o = <String, dynamic>{
      't': t,
      'text': text,
      'toolName': toolName,
      'state': state,
      'ts': ts,
      'status': status,
    };
    if (fileAid.isNotEmpty) {
      o['fileAid'] = fileAid;
      o['fileCid'] = fileCid;
      o['fileName'] = fileName;
      o['fileSize'] = fileSize;
    }
    if (clarifyReqId.isNotEmpty) {
      o['clarityReqId'] = clarifyReqId;
      if (clarifyQs != null) o['clarityQs'] = clarifyQs;
      o['clarityAnswers'] = clarifyAnswers;
      o['claritySent'] = clarifySent;
      o['clarityDeclined'] = clarifyDeclined;
    }
    return o;
  }

  static Msg fromJson(Map<String, dynamic> o) => Msg(
        t: (o['t'] ?? MsgType.note) as String,
        text: (o['text'] ?? '') as String,
        toolName: (o['toolName'] ?? '') as String,
        state: (o['state'] ?? '') as String,
        ts: _asInt(o['ts'], DateTime.now().millisecondsSinceEpoch),
        fileAid: (o['fileAid'] ?? '') as String,
        fileCid: (o['fileCid'] ?? '') as String,
        fileName: (o['fileName'] ?? '') as String,
        fileSize: _asInt(o['fileSize']),
        clarifyReqId: (o['clarityReqId'] ?? '') as String,
        clarifyQs: o['clarifyQs'] is Map
            ? Map<String, dynamic>.from(o['clarifyQs'] as Map<dynamic, dynamic>)
            : null,
        clarifyAnswers: o['clarityAnswers'] is Map
            ? Map<String, dynamic>.from(o['clarityAnswers'] as Map<dynamic, dynamic>)
            : <String, dynamic>{},
        clarifySent: o['claritySent'] == true,
        clarifyDeclined: o['clarityDeclined'] == true,
      );
}

class Attachment {
  Attachment({required this.name, required this.path, this.mime = 'application/octet-stream', this.size = 0});

  final String name;
  final String path;
  final String mime;
  final int size;
}

/// One live streaming reply, kept per conversation so a chat keeps running
/// while the user is somewhere else in the app.
class Run {
  Run({required this.cid, required this.msgs});

  final String cid;
  List<Msg> msgs;
  bool streaming = true;
  bool cancelled = false;
  Msg? reason;
  final Map<String, Msg> tools = <String, Msg>{};
  final Map<int, Msg> parts = <int, Msg>{};
}

int _asInt(Object? v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

String clip(String s, int n) => s.length > n ? '${s.substring(0, n)}…' : s;

String humanSize(int n) {
  if (n < 1024) return '$n B';
  if (n < 1048576) return '${(n / 1024).toStringAsFixed(1)} KB';
  if (n < 1073741824) return '${(n / 1048576).toStringAsFixed(1)} MB';
  return '${(n / 1073741824).toStringAsFixed(2)} GB';
}

String clockOf(int ts) {
  final DateTime d = DateTime.fromMillisecondsSinceEpoch(ts);
  return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

String whenOf(int ts) {
  if (ts <= 0) return '';
  final int diff = DateTime.now().millisecondsSinceEpoch - ts;
  if (diff < 60000) return 'الآن';
  if (diff < 3600000) return '${diff ~/ 60000} د';
  if (diff < 86400000) return '${diff ~/ 3600000} س';
  if (diff < 604800000) return '${diff ~/ 86400000} ي';
  final DateTime d = DateTime.fromMillisecondsSinceEpoch(ts);
  return '${d.day}/${d.month}';
}

String fileIcon(String n) {
  final String l = n.toLowerCase();
  if (l.endsWith('.apk')) return '📱';
  if (l.endsWith('.aab')) return '📦';
  if (RegExp(r'\.(zip|rar|7z|tar|gz|tgz)$').hasMatch(l)) return '🗜';
  if (RegExp(r'\.(png|jpg|jpeg|webp|gif|bmp)$').hasMatch(l)) return '🖼';
  if (l.endsWith('.pdf')) return '📕';
  if (RegExp(r'\.(docx?|rtf|odt)$').hasMatch(l)) return '📄';
  if (RegExp(r'\.(xlsx?|csv|ods)$').hasMatch(l)) return '📊';
  if (RegExp(r'\.(pptx?|odp)$').hasMatch(l)) return '📽';
  if (RegExp(r'\.(mp3|wav|ogg|m4a)$').hasMatch(l)) return '🎵';
  if (RegExp(r'\.(mp4|mkv|avi|mov)$').hasMatch(l)) return '🎬';
  if (RegExp(r'\.(java|py|js|kt|xml|json|html|css|cpp|c|h|dart)$').hasMatch(l)) return '⌨️';
  if (l.endsWith('.txt') || l.endsWith('.md')) return '📝';
  return '📄';
}

String mimeOf(String name) {
  final String n = name.toLowerCase();
  if (n.endsWith('.apk')) return 'application/vnd.android.package-archive';
  if (n.endsWith('.zip')) return 'application/zip';
  if (n.endsWith('.txt') || n.endsWith('.md') || n.endsWith('.log')) return 'text/plain';
  if (n.endsWith('.json')) return 'application/json';
  if (n.endsWith('.png')) return 'image/png';
  if (n.endsWith('.jpg') || n.endsWith('.jpeg')) return 'image/jpeg';
  if (n.endsWith('.pdf')) return 'application/pdf';
  if (n.endsWith('.mp4')) return 'video/mp4';
  if (n.endsWith('.mp3')) return 'audio/mpeg';
  return 'application/octet-stream';
}
