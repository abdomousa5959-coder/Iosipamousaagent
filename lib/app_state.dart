import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'api.dart';
import 'i18n/tr.dart';
import 'models.dart';
import 'native.dart';
import 'prefs.dart';
import 'store/chat_store.dart';
import 'store/sqflite_store.dart';

/// One place for all app state and behaviour: the same jobs MainActivity did,
/// split out of the widgets so the screens stay simple.
class AppState extends ChangeNotifier {
  AppState({ChatStore? store}) : store = store ?? SqliteChatStore();

  /// Everything that survives a restart: conversations, messages, files.
  final ChatStore store;

  late final Prefs prefs;
  late final Api api;

  static const String defaultServer = Api.defaultServer;
  static const String appName = '🇪🇬 mousa agent 🇪🇬';

  bool ready = false;
  String view = 'gate'; // gate | home | chat | files | settings
  final List<Conv> convs = <Conv>[];
  List<Msg> msgs = <Msg>[];
  Conv? currentConv;
  final Map<String, Run> runs = <String, Run>{};
  final List<Attachment> attachments = <Attachment>[];
  final Map<String, StoredFile> localFiles = <String, StoredFile>{};

  String search = '';
  String status = '';
  String gateError = '';
  String uploadText = '';
  int uploadPct = 0;
  bool uploading = false;
  bool busy = false;

  /// True when the last server call failed, so the UI can say "you are seeing
  /// the saved copy" instead of showing an empty screen.
  bool offline = false;

  /// Set when the local database could not be opened; the app then works from
  /// memory only instead of crashing.
  bool cacheDisabled = false;

  String theme = 'auto';
  String lang = 'system';

  String chatFilter = '';
  String deviceId = '';

  int _toolSeq = 0;
  bool _disposed = false;

  String get version => '1.0.1';

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Boot: cache first, network second
  // ---------------------------------------------------------------------------

  Future<void> boot() async {
    prefs = await Prefs.open();
    api = Api(prefs);
    theme = prefs.str(Prefs.kTheme, 'auto');
    lang = prefs.str(Prefs.kLang, 'system');
    kLang = lang;

    try {
      await store.open();
      await loadCache();
    } catch (e) {
      // The on-device database is an optimisation: if it cannot be opened the
      // app still has to run, just without a cache.
      cacheDisabled = true;
      ErrorLog.add('store.open: $e');
    }
    deviceId = await api.deviceId();
    ready = true;

    if (api.loggedIn || api.password.isNotEmpty) {
      view = 'home';
      notifyListeners();
      unawaited(refreshInBackground());
    } else {
      showGate('');
    }
    notifyListeners();
  }

  /// Loads conversations, files and the last open chat from the device.
  Future<void> loadCache() async {
    final List<Conv> cached = await store.loadConversations();
    convs
      ..clear()
      ..addAll(cached);
    final List<StoredFile> files = await store.loadFiles();
    localFiles.clear();
    for (final StoredFile f in files) {
      localFiles['${f.cid}|${f.name}'] = f;
    }
    for (final Conv c in convs) {
      final List<String> names = files
          .where((StoredFile f) => f.cid == c.id)
          .map((StoredFile f) => f.name)
          .toList();
      for (final String n in names) {
        if (!c.files.contains(n)) c.files.add(n);
      }
    }
  }

  /// Runs after the cached UI is already on screen.
  Future<void> refreshInBackground() async {
    await normalizeOutbox();
    await ensureLogin();
    await syncConversations(false);
    if (view == 'chat' && currentConv != null) {
      await refreshChat(currentConv!);
    }
  }

  /// Anything still marked pending was interrupted (app closed mid-send).
  Future<void> normalizeOutbox() async {
    final List<({String cid, Msg msg})> pending = await store.pendingMessages();
    bool changed = false;
    for (final ({String cid, Msg msg}) p in pending) {
      if (p.msg.status == MsgStatus.pending) {
        await store.setMessageStatus(p.cid, p.msg.ts, MsgStatus.failed);
        p.msg.status = MsgStatus.failed;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  Future<void> ensureLogin() async {
    final String pw = api.password;
    if (pw.isEmpty) return;
    final LoginResult r = await api.login(pw);
    offline = api.lastCallFailed;
    if (!r.ok && !api.loggedIn) {
      // Stay on the cached copy; the gate only comes back if there is nothing
      // on the device to show.
      if (convs.isEmpty) showGate(r.error);
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Navigation
  // ---------------------------------------------------------------------------

  void showGate(String err) {
    view = 'gate';
    currentConv = null;
    gateError = err;
    status = '';
    notifyListeners();
  }

  void showHome() {
    view = 'home';
    currentConv = null;
    chatFilter = '';
    status = '';
    notifyListeners();
  }

  void showFiles() {
    view = 'files';
    currentConv = null;
    status = '';
    notifyListeners();
  }

  void showSettings() {
    view = 'settings';
    currentConv = null;
    status = '';
    notifyListeners();
  }

  bool back() {
    if (view == 'chat' || view == 'settings' || view == 'files') {
      showHome();
      return true;
    }
    return false;
  }

  void setTheme(String name) {
    theme = name;
    prefs.setStr(Prefs.kTheme, name);
    notifyListeners();
  }

  void setLang(String code) {
    lang = code;
    kLang = code;
    prefs.setStr(Prefs.kLang, code);
    notifyListeners();
  }

  void setStatus(String s) {
    status = s;
    notifyListeners();
  }

  void toast(String s) {
    _lastToast = s;
    notifyListeners();
  }

  String? _lastToast;
  String? takeToast() {
    final String? t = _lastToast;
    _lastToast = null;
    return t;
  }

  void setSearch(String s) {
    search = s.trim().toLowerCase();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Conversations
  // ---------------------------------------------------------------------------

  List<Conv> visibleConvs() {
    final List<Conv> l = convs.where((Conv c) {
      if (search.isEmpty) return true;
      return c.title.toLowerCase().contains(search) ||
          c.snippet.toLowerCase().contains(search) ||
          c.id.toLowerCase().contains(search);
    }).toList();
    l.sort((Conv a, Conv b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      if (b.updated != a.updated) return b.updated.compareTo(a.updated);
      return b.created.compareTo(a.created);
    });
    return l;
  }

  Conv? findConv(String id) {
    for (final Conv c in convs) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Writes the conversation list to the device. Fire and forget: the UI never
  /// waits on the disk.
  void saveConvs() {
    if (cacheDisabled) return;
    unawaited(store
        .upsertConversations(List<Conv>.of(convs))
        .catchError((Object e) => ErrorLog.add('saveConvs: $e')));
  }

  Future<void> newChat() async {
    if (!api.loggedIn && api.password.isEmpty) {
      showGate('');
      return;
    }
    busy = true;
    setStatus('بنفتح محادثة جديدة…');
    final String cid = await api.newConversation();
    busy = false;
    offline = api.lastCallFailed;
    if (cid.isEmpty) {
      setStatus('');
      toast(offline ? 'مفيش نت — جرّب تاني لما النت يرجع' : '⚠ فشل إنشاء محادثة — جرّب تاني');
      notifyListeners();
      return;
    }
    final Conv c = Conv(id: cid, created: _now, updated: _now);
    convs.insert(0, c);
    saveConvs();
    setStatus('');
    openChat(c);
  }

  Future<void> syncConversations(bool announce) async {
    if (!api.loggedIn) {
      if (announce) toast('سجّل دخول الأول');
      return;
    }
    if (announce) setStatus('بجيب محادثاتك من السيرفر…');
    final List<Conv> fromServer = await api.listConversations();
    offline = api.lastCallFailed;
    if (announce) setStatus('');
    int added = 0;
    final List<String> deleted = await store.deletedIds();
    for (final Conv s in fromServer) {
      if (s.id.isEmpty || deleted.contains(s.id)) continue;
      final Conv? ex = findConv(s.id);
      if (ex == null) {
        convs.add(s);
        added++;
      } else {
        if (s.title.isNotEmpty) ex.title = s.title;
        if (s.updated > ex.updated) ex.updated = s.updated;
        ex.pinned = ex.pinned || s.pinned;
      }
    }
    saveConvs();
    notifyListeners();
    if (announce) {
      if (offline) {
        toast('مفيش نت — بتشوف النسخة المحفوظة');
      } else {
        toast(added > 0 ? '✅ رجّعنا $added محادثة' : '✅ محدّث');
      }
    }
    if (!offline) unawaited(prefetchPreviews());
  }

  Future<void> prefetchPreviews() async {
    if (runs.isNotEmpty || offline) return;
    int done = 0;
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 25));
    for (final Conv c in List<Conv>.of(convs)) {
      if (done >= 3) break;
      if (runs.isNotEmpty || offline) break;
      if (DateTime.now().isAfter(deadline)) break;
      if (c.snippet.isNotEmpty) continue;
      try {
        final List<dynamic> arr = await api.conversationMessages(c.id);
        if (api.lastCallFailed) {
          offline = true;
          break;
        }
        String first = '';
        int count = 0;
        for (final dynamic m in arr) {
          if (m is! Map<String, dynamic>) continue;
          final String role = (m['role'] ?? '') as String;
          final List<dynamic>? ps = m['parts'] as List<dynamic>?;
          if (ps == null) continue;
          for (final dynamic p in ps) {
            if (p is! Map<String, dynamic>) continue;
            if (p['type'] != 'text') continue;
            final String tx = (p['text'] ?? '') as String;
            if (tx.trim().isEmpty) continue;
            if (role == 'user' && first.isEmpty) first = tx;
            count++;
          }
        }
        c.snippet = clip(first.replaceAll(RegExp(r'\s+'), ' '), 130);
        c.msgCount = count;
        done++;
        saveConvs();
        notifyListeners();
      } catch (e) {
        ErrorLog.add('prefetch: $e');
      }
      await Future<void>.delayed(const Duration(milliseconds: 600));
    }
  }

  void togglePin(Conv c) {
    c.pinned = !c.pinned;
    saveConvs();
    notifyListeners();
  }

  void renameConv(Conv c, String name) {
    if (name.trim().isNotEmpty) c.title = name.trim();
    saveConvs();
    notifyListeners();
  }

  Future<void> deleteConv(Conv c) async {
    convs.removeWhere((Conv x) => x.id == c.id);
    await store.markDeleted(c.id);
    await store.deleteConversation(c.id);
    localFiles.removeWhere((String k, StoredFile v) => v.cid == c.id);
    saveConvs();
    if (currentConv?.id == c.id) showHome();
    toast('اتحذفت — تقدر ترجّعها');
  }

  void copyText(String s) {
    Clipboard.setData(ClipboardData(text: s));
    toast('اتنسخ ✅');
  }

  Future<void> copyLastReply(Conv c) async {
    final List<Msg> list = (c.id == (currentConv?.id ?? ''))
        ? msgs
        : await store.loadMessages(c.id);
    for (int i = list.length - 1; i >= 0; i--) {
      final Msg m = list[i];
      if (m.t == MsgType.ai && m.text.trim().isNotEmpty) {
        copyText(m.text);
        return;
      }
    }
    toast('مفيش رد للنسخ');
  }

  Future<void> replayConv(Conv c) async {
    setStatus('بنجيب المحادثة من السيرفر…');
    final List<dynamic> arr = await api.conversationMessages(c.id);
    offline = api.lastCallFailed;
    setStatus('');
    await openChat(c);
    if (!offline) {
      buildFromServer(arr);
      notifyListeners();
      await saveMsgs();
    } else {
      toast('مفيش نت — بتشوف النسخة المحفوظة');
    }
  }

  Future<void> exportConv(Conv c) async {
    final StringBuffer sb = StringBuffer()
      ..writeln('$appName — ${c.title.isEmpty ? 'محادثة' : c.title}')
      ..writeln(c.id)
      ..writeln('=' * 50)
      ..writeln();
    final List<Msg> list = (c.id == (currentConv?.id ?? ''))
        ? msgs
        : await store.loadMessages(c.id);
    for (final Msg m in list) {
      if (m.text.trim().isEmpty) continue;
      if (m.t == MsgType.user) {
        sb
          ..writeln('👤 أنت:')
          ..writeln(m.text)
          ..writeln();
      } else if (m.t == MsgType.ai) {
        sb
          ..writeln('🤖 الوكيل:')
          ..writeln(m.text)
          ..writeln();
      } else if (m.t == MsgType.tool) {
        sb
          ..writeln('🔧 ${m.toolName}')
          ..writeln();
      }
    }
    try {
      await SharePlus.instance.share(ShareParams(text: sb.toString(), subject: c.title));
    } catch (_) {
      toast('مش قادر أشارك');
    }
  }

  // ---------------------------------------------------------------------------
  // Messages
  // ---------------------------------------------------------------------------

  Future<void> saveMsgsFor(String cid, List<Msg> list) async {
    if (cacheDisabled) return;
    try {
      await store.replaceMessages(cid, List<Msg>.of(list));
    } catch (e) {
      ErrorLog.add('saveMsgs: $e');
    }
  }

  Future<void> saveMsgs() async {
    if (currentConv == null) return;
    await saveMsgsFor(currentConv!.id, msgs);
  }

  Future<void> updateConvMeta(String cid, List<Msg> list) async {
    await saveMsgsFor(cid, list);
    final Conv? c = findConv(cid);
    if (c == null) return;
    String last = '';
    for (int i = list.length - 1; i >= 0; i--) {
      final Msg m = list[i];
      if (m.text.trim().isNotEmpty) {
        last = m.text.trim();
        break;
      }
    }
    if (last.isNotEmpty) c.snippet = clip(last, 60);
    c.updated = _now;
    if (c.title.isEmpty) c.title = clip(last, 38);
    saveConvs();
    notifyListeners();
  }

  List<Msg> msgsOf(String cid) {
    final Run? r = runs[cid];
    if (r != null) return r.msgs;
    if (currentConv != null && currentConv!.id == cid) return msgs;
    return <Msg>[];
  }

  bool isStreaming(String cid) => runs[cid]?.streaming == true;

  // ---------------------------------------------------------------------------
  // Opening a conversation: cached messages first, then the server
  // ---------------------------------------------------------------------------

  Future<void> openChat(Conv c) async {
    view = 'chat';
    currentConv = c;
    chatFilter = '';
    prefs.setStr(Prefs.kLastChat, c.id);
    final Run? live = runs[c.id];
    msgs = live?.msgs ?? <Msg>[];
    notifyListeners();

    if (msgs.isEmpty) {
      final List<Msg> cached = await store.loadMessages(c.id);
      if (view != 'chat' || currentConv?.id != c.id) return;
      msgs = cached;
      notifyListeners();
    }

    if (isStreaming(c.id)) {
      setStatus('المحادثة دي شغالة…');
      return;
    }
    unawaited(refreshChat(c));
  }

  /// Pulls the conversation from the server and merges it under the local copy.
  Future<void> refreshChat(Conv c) async {
    if (msgs.isEmpty) setStatus('بنجيب المحادثة من السيرفر…');
    final List<dynamic> arr = await api.conversationMessages(c.id);
    offline = api.lastCallFailed;
    setStatus('');
    if (offline) {
      notifyListeners();
      return;
    }
    if (view != 'chat' || currentConv?.id != c.id) return;
    if (runs.containsKey(c.id)) return;
    buildFromServer(arr);
    notifyListeners();
    await saveMsgs();
  }

  void buildFromServer(List<dynamic> arr) {
    msgs.clear();
    for (final dynamic m in arr) {
      if (m is! Map<String, dynamic>) continue;
      final String role = (m['role'] ?? '') as String;
      final List<dynamic>? ps = m['parts'] as List<dynamic>?;
      if (ps == null) continue;
      for (final dynamic p in ps) {
        if (p is! Map<String, dynamic>) continue;
        final String type = (p['type'] ?? '') as String;
        if (type == 'text') {
          final String tx = (p['text'] ?? '') as String;
          if (tx.trim().isEmpty) continue;
          msgs.add(Msg(t: role == 'user' ? MsgType.user : MsgType.ai, text: tx));
        } else if (type == 'reasoning') {
          final String tx = (p['text'] ?? '') as String;
          if (tx.trim().isEmpty) continue;
          msgs.add(Msg(t: MsgType.reason, text: tx));
        } else if (type == 'dynamic-tool') {
          final String errTxt = (p['errorText'] ?? '') as String;
          msgs.add(Msg(
            t: MsgType.tool,
            toolName: (p['toolName'] ?? 'أداة') as String,
            state: errTxt.isEmpty ? 'تم' : 'خطأ',
            text: clip(fmt(p['output']), 400),
          ));
        } else if (type == 'file') {
          final String fn = (p['filename'] ?? 'ملف') as String;
          msgs.add(Msg(t: MsgType.note, text: '📎 $fn'));
          if (currentConv != null && !currentConv!.files.contains(fn)) {
            currentConv!.files.add(fn);
            unawaited(store.recordFile(StoredFile(cid: currentConv!.id, name: fn)));
          }
        }
      }
    }
    String first = '';
    for (final Msg m in msgs) {
      if (m.t == MsgType.user && m.text.isNotEmpty) {
        first = m.text;
        break;
      }
    }
    if (currentConv != null && first.isNotEmpty) {
      currentConv!.snippet = clip(first.replaceAll(RegExp(r'\s+'), ' '), 130);
    }
    saveConvs();
  }

  bool hasPendingClarify(List<Msg> list) {
    for (int i = list.length - 1; i >= 0; i--) {
      final Msg m = list[i];
      if (m.t == MsgType.clarify) return !m.clarifySent && !m.clarifyDeclined;
      if (m.t == MsgType.user) return false;
    }
    return false;
  }

  // ---------------------------------------------------------------------------
  // Sending + streaming
  // ---------------------------------------------------------------------------

  Future<void> send(String text) async {
    if (currentConv == null) {
      await newChat();
      if (currentConv == null) return;
    }
    final String cid = currentConv!.id;
    final Run? liveRun = runs[cid];
    if (liveRun != null) msgs = liveRun.msgs;

    final Msg u = Msg(t: MsgType.user, status: MsgStatus.pending);
    final String filesTxt = attachments.map((Attachment a) => '📎 ${a.name}').join('\n');
    u.text = text.isEmpty ? filesTxt : '$text\n$filesTxt';
    msgs.add(u);
    notifyListeners();
    await store.appendMessage(cid, u);

    if (currentConv!.title.isEmpty) {
      currentConv!.title = clip(text.isEmpty ? 'محادثة بملفات' : text, 38);
    }
    currentConv!.snippet = clip(text.isEmpty ? '(ملفات)' : text, 60);
    currentConv!.updated = _now;
    saveConvs();
    unawaited(updateConvMeta(cid, msgs));

    if (attachments.isEmpty) {
      unawaited(streamReply(cid, null, text, userMsg: u));
      return;
    }

    final List<Attachment> toSend = List<Attachment>.of(attachments);
    attachments.clear();
    notifyListeners();
    uploading = true;
    uploadText = 'بنرفع 1/${toSend.length}…';
    uploadPct = 0;
    notifyListeners();

    final List<Map<String, dynamic>> parts = <Map<String, dynamic>>[];
    final List<String> names = <String>[];
    int idx = 0;
    for (final Attachment a in toSend) {
      idx++;
      final int cur = idx;
      try {
        final List<int> data = await File(a.path).readAsBytes();
        final Uploaded? up = await api.uploadFile(
          cid,
          a.name,
          a.mime,
          data,
          onProgress: (int done, int total) {
            final int pct = total > 0 ? done * 100 ~/ total : 0;
            uploadText = 'بنرفع $cur/${toSend.length} · ${a.name} · $pct%';
            uploadPct = pct;
            notifyListeners();
          },
        );
        if (up == null) continue;
        final Msg fm = Msg(
          t: MsgType.file,
          fileAid: up.aid,
          fileCid: cid,
          fileName: up.name,
          fileSize: up.size,
        );
        msgs.add(fm);
        await store.appendMessage(cid, fm);
        await store.recordFile(StoredFile(
          cid: cid,
          name: up.name,
          aid: up.aid,
          size: up.size,
        ));
        notifyListeners();
        parts.add(<String, dynamic>{
          'type': 'file',
          'artifactId': up.aid,
          'mediaType': up.mime,
          'filename': up.name,
        });
        names.add(up.name);
        if (currentConv != null && !currentConv!.files.contains(up.name)) {
          currentConv!.files.add(up.name);
        }
      } catch (e) {
        ErrorLog.add('upload: $e');
      }
    }

    uploading = false;
    uploadText = '';
    notifyListeners();

    if (parts.length <= 1) {
      u.status = MsgStatus.failed;
      await store.setMessageStatus(cid, u.ts, MsgStatus.failed);
      notifyListeners();
      toast('⚠ فشل رفع الملفات');
      return;
    }
    final String manifest = buildManifest(names);
    final String body = (text.isEmpty ? 'دي ملفاتي' : text) + (manifest.isEmpty ? '' : '\n\n$manifest');
    parts.add(<String, dynamic>{'type': 'text', 'text': body});
    unawaited(streamReply(cid, parts, null, userMsg: u));
  }

  /// Re-sends a message that never reached the server.
  Future<void> retryMessage(Msg m) async {
    if (currentConv == null) return;
    final String cid = currentConv!.id;
    final int idx = msgs.indexOf(m);
    if (idx >= 0) msgs.removeAt(idx);
    m.status = MsgStatus.sent;
    await saveMsgs();
    notifyListeners();
    final String text = m.text.trim();
    unawaited(streamReply(cid, null, text, userMsg: m));
  }

  String buildManifest(List<String> names) {
    if (names.isEmpty) return '';
    final StringBuffer sb = StringBuffer('الملفات المرفقة في /scratch/input/ — افتحها بالأدوات:\n');
    for (final String n in names) {
      final String low = n.toLowerCase();
      sb.write('• $n — ');
      if (RegExp(r'\.(png|jpg|jpeg|webp|gif|bmp|heic|avif)$').hasMatch(low)) {
        sb.write('صورة → استخدم view_image');
      } else if (RegExp(r'\.(zip|rar|7z|tar|gz|tgz|xz|bz2)$').hasMatch(low)) {
        sb.write('أرشيف → فك ضغطه ثم اقرأ');
      } else if (low.endsWith('.pdf')) {
        sb.write('PDF → pdftotext');
      } else if (RegExp(r'\.(docx?|xlsx?|pptx?|odt|ods|rtf)$').hasMatch(low)) {
        sb.write('Office → python-docx/openpyxl أو فك الـzip');
      } else if (low.endsWith('.apk')) {
        sb.write('APK → فك الـzip واقرأ المانيفست');
      } else {
        sb.write('اقرأ محتواه');
      }
      sb.write('\n');
    }
    sb.write('اقرا محتوى كل ملف فعليًا قبل ما ترد.');
    return sb.toString();
  }

  void stopStream() {
    final Conv? c = currentConv;
    if (c == null) return;
    final Run? r = runs[c.id];
    if (r == null) return;
    r.cancelled = true;
    toast('وقفنا الرد في المحادثة دي');
  }

  Future<void> streamReply(
    String cid,
    List<Map<String, dynamic>>? parts,
    String? text, {
    Msg? userMsg,
  }) async {
    if (runs.containsKey(cid) && runs[cid]!.streaming) return;
    final Run run = runs[cid] ?? Run(cid: cid, msgs: msgsOf(cid));
    runs[cid] = run;
    run.streaming = true;
    run.cancelled = false;
    run.reason = null;
    run.tools.clear();
    setStatus('بيفكر…');

    final Msg ai = Msg(t: MsgType.ai, text: '');
    run.msgs.add(ai);
    _renderRun(run);

    bool done = false;
    bool broken = false;
    bool networkError = false;
    final StringBuffer buf = StringBuffer();

    try {
      final Stream<String> lines =
          parts != null ? api.sendStreamParts(cid, parts) : api.sendStream(cid, text ?? '');
      await for (final String raw in lines) {
        if (run.cancelled) break;
        final String t = raw.trim();
        if (t.isEmpty) continue;
        String pl;
        if (t.startsWith('data:')) {
          pl = t.substring(5).trim();
        } else if (t.startsWith(':') || t.startsWith('id:') || t.startsWith('event:')) {
          continue;
        } else {
          pl = t;
        }
        if (pl.isEmpty) continue;
        if (pl == '[DONE]') {
          done = true;
          break;
        }
        Map<String, dynamic> ev;
        try {
          final dynamic d = jsonDecode(pl);
          if (d is! Map<String, dynamic>) continue;
          ev = d;
        } catch (_) {
          continue;
        }
        final String type = (ev['type'] ?? '') as String;
        if (type == 'finish') done = true;

        if (type == 'reasoning-start' || type == 'reasoning-delta') {
          final String d = (ev['delta'] ?? '') as String;
          if (run.reason == null) {
            run.reason = Msg(t: MsgType.reason, text: '');
            final int at = run.msgs.isEmpty ? 0 : run.msgs.length - 1;
            run.msgs.insert(at, run.reason!);
          }
          if (d.isNotEmpty) run.reason!.text = '${run.reason!.text}$d';
          _renderRun(run);
        } else if (type == 'reasoning-end') {
          run.reason = null;
          _renderRun(run);
        } else if (type == 'text-delta') {
          buf.write((ev['delta'] ?? '') as String);
          ai.text = buf.toString();
          _renderRun(run);
        } else if (type == 'tool-input-start') {
          final String tn = (ev['toolName'] ?? 'أداة') as String;
          final String tcid = (ev['toolCallId'] ?? '$tn#${++_toolSeq}') as String;
          final Msg tm = Msg(t: MsgType.tool, toolName: tn, state: 'شغال', toolId: tcid);
          run.tools[tcid] = tm;
          run.msgs.add(tm);
          _renderRun(run);
        } else if (type == 'tool-input-available') {
          final String tn = (ev['toolName'] ?? 'أداة') as String;
          final String tcid = (ev['toolCallId'] ?? 'cur') as String;
          Msg? tm = run.tools[tcid];
          if (tm == null) {
            tm = Msg(t: MsgType.tool, toolName: tn, state: 'شغال', toolId: tcid);
            run.tools[tcid] = tm;
            run.msgs.add(tm);
          }
          tm.text = fmt(ev['input']);
          _renderRun(run);
        } else if (type == 'tool-output-available') {
          final String tcid = (ev['toolCallId'] ?? '') as String;
          final String outStr = fmt(ev['output']);
          Msg? tm = tcid.isEmpty ? null : run.tools[tcid];
          if (tm == null) {
            for (int i = run.msgs.length - 1; i >= 0; i--) {
              final Msg m = run.msgs[i];
              if (m.t == MsgType.tool && m.state == 'شغال') {
                tm = m;
                break;
              }
            }
          }
          if (tm != null) {
            tm.state = 'تم';
            tm.text = clip(outStr, 20000);
          }
          _renderRun(run);
        } else if (type == 'start') {
          setStatus('بيكتب…');
        } else if (type == 'note') {
          final String noteTxt = (ev['text'] ?? '') as String;
          if (noteTxt.isNotEmpty) setStatus(noteTxt);
        } else if (type == 'data-file-shared') {
          final Map<String, dynamic> fd = (ev['data'] as Map<String, dynamic>?) ?? ev;
          final Msg fm = Msg(
            t: MsgType.file,
            fileCid: cid,
            fileAid: (fd['artifactId'] ?? '') as String,
            fileName: (fd['filename'] ?? 'ملف') as String,
            fileSize: (fd['sizeBytes'] is num) ? (fd['sizeBytes'] as num).toInt() : 0,
          );
          run.msgs.add(fm);
          unawaited(store.appendMessage(cid, fm));
          unawaited(store.recordFile(StoredFile(
            cid: cid,
            name: fm.fileName,
            aid: fm.fileAid,
            size: fm.fileSize,
          )));
          _renderRun(run);
          if (prefs.flag(Prefs.kNotify, true)) {
            Native.notify('ملف جاهز', fm.fileName);
          }
        } else if (type == 'data-clarify-request') {
          final Map<String, dynamic> cd = (ev['data'] as Map<String, dynamic>?) ?? ev;
          final String rid = (cd['requestId'] ?? ev['id'] ?? '') as String;
          for (int i = run.msgs.length - 1; i >= 0; i--) {
            final Msg old = run.msgs[i];
            if (old.t == MsgType.clarify && !old.clarifySent && !old.clarifyDeclined) {
              old.clarifyDeclined = true;
            }
          }
          for (int i = run.msgs.length - 1; i >= 0; i--) {
            final Msg m2 = run.msgs[i];
            if (m2.t == MsgType.ai && m2.text.trim().isEmpty) {
              run.msgs.removeAt(i);
            } else {
              break;
            }
          }
          run.msgs.add(Msg(
            t: MsgType.clarify,
            clarifyReqId: rid,
            clarifyQs: cd,
            clarifyAnswers: <String, dynamic>{},
          ));
          _renderRun(run);
          setStatus('الوكيل مستني إجابتك');
        }
      }
      broken = !done;
      offline = false;
    } catch (e) {
      broken = true;
      networkError = true;
      offline = true;
      ErrorLog.add('stream: $e');
      run.msgs.add(Msg(t: MsgType.note, text: '⚠ انقطع الاتصال — بجيب الرد من السيرفر…'));
      _renderRun(run);
    }

    final bool pendingClarify = hasPendingClarify(run.msgs);
    run.streaming = false;
    runs.remove(cid);
    if (pendingClarify) {
      if (userMsg != null) {
        userMsg.status = MsgStatus.sent;
        unawaited(store.setMessageStatus(cid, userMsg.ts, MsgStatus.sent));
      }
      setStatus('الوكيل مستني إجابتك');
      _renderRun(run);
      notifyListeners();
      return;
    }
    setStatus('');

    if (userMsg != null) {
      userMsg.status = networkError ? MsgStatus.failed : MsgStatus.sent;
      unawaited(store.setMessageStatus(cid, userMsg.ts, userMsg.status));
    }

    if (networkError) {
      for (int i = run.msgs.length - 1; i >= 0; i--) {
        final Msg m = run.msgs[i];
        if (m.t == MsgType.note && m.text.startsWith('⚠ انقطع')) run.msgs.removeAt(i);
      }
      if (ai.text.trim().isEmpty) run.msgs.remove(ai);
      run.msgs.add(Msg(t: MsgType.note, text: '⚠ مفيش نت — الرسالة محفوظة، اضغط إعادة المحاولة'));
      _renderRun(run);
      await saveMsgsFor(cid, run.msgs);
      notifyListeners();
      return;
    }

    if ((ai.text.trim().isEmpty) && !run.cancelled) {
      setStatus('بنتابع الرد من السيرفر…');
      unawaited(resumeListen(cid, run));
      return;
    }

    if (broken) {
      setStatus('بنجيب الرد الكامل من السيرفر…');
      final List<dynamic> arr = await api.conversationMessages(cid);
      setStatus('');
      final int before = run.msgs.length;
      if (ai.text.trim().isEmpty) run.msgs.remove(ai);
      final List<Msg> extra = parseServerMsgs(arr);
      if (extra.isNotEmpty) {
        Msg? lastAi;
        for (final Msg x in extra) {
          if (x.t == MsgType.ai) lastAi = x;
        }
        if (lastAi != null && lastAi.text.trim().isNotEmpty) {
          if (!run.msgs.contains(ai)) run.msgs.add(ai);
          ai.text = lastAi.text;
        }
        if (run.msgs.length == before) run.msgs.addAll(extra);
      }
      for (int i = run.msgs.length - 1; i >= 0; i--) {
        final Msg m = run.msgs[i];
        if (m.t == MsgType.note && m.text.startsWith('⚠ انقطع')) run.msgs.removeAt(i);
      }
      _renderRun(run);
      await saveMsgsFor(cid, run.msgs);
      saveConvs();
      toast('✅ رجّعنا الرد الكامل');
      if (prefs.flag(Prefs.kNotify, true)) {
        Native.notify('✅ الرد خلص', 'افتح التطبيق تشوف النتيجة');
      }
      return;
    }

    if (ai.text.trim().isEmpty) {
      run.msgs.remove(ai);
    } else if (currentConv != null && currentConv!.title.isEmpty) {
      currentConv!.title = clip(ai.text.trim(), 38);
    }
    await updateConvMeta(cid, run.msgs);
    if (currentConv != null && cid == currentConv!.id) currentConv!.updated = _now;
    _renderRun(run);
    saveConvs();
    if (prefs.flag(Prefs.kNotify, true)) {
      Native.notify('✅ الرد خلص', 'افتح التطبيق تشوف النتيجة');
    }
  }

  void _renderRun(Run run) {
    if (currentConv != null && currentConv!.id == run.cid && view == 'chat') {
      msgs = run.msgs;
    }
    notifyListeners();
  }

  List<Msg> parseServerMsgs(List<dynamic> arr) {
    final List<Msg> out = <Msg>[];
    for (final dynamic m in arr) {
      if (m is! Map<String, dynamic>) continue;
      final String role = (m['role'] ?? '') as String;
      final List<dynamic>? ps = m['parts'] as List<dynamic>?;
      if (ps == null) continue;
      for (final dynamic p in ps) {
        if (p is! Map<String, dynamic>) continue;
        final String type = (p['type'] ?? '') as String;
        if (type == 'text') {
          final String tx = (p['text'] ?? '') as String;
          if (tx.trim().isEmpty) continue;
          out.add(Msg(t: role == 'user' ? MsgType.user : MsgType.ai, text: tx));
        } else if (type == 'reasoning') {
          final String tx = (p['text'] ?? '') as String;
          if (tx.trim().isEmpty) continue;
          out.add(Msg(t: MsgType.reason, text: tx));
        } else if (type == 'dynamic-tool') {
          final String errTxt = (p['errorText'] ?? '') as String;
          out.add(Msg(
            t: MsgType.tool,
            toolName: (p['toolName'] ?? 'أداة') as String,
            state: errTxt.isEmpty ? 'تم' : 'خطأ',
            text: clip(fmt(p['output']), 400),
          ));
        } else if (type == 'file') {
          out.add(Msg(t: MsgType.note, text: '📎 ${(p['filename'] ?? 'ملف')}'));
        }
      }
    }
    return out;
  }

  Future<void> resumeListen(String cid, [Run? existing]) async {
    if (cid.isEmpty) return;
    final Run run = existing ?? runs[cid] ?? Run(cid: cid, msgs: msgsOf(cid));
    runs[cid] = run;
    run.streaming = true;
    run.cancelled = false;
    run.parts.clear();
    setStatus('الوكيل بيكمّل الشغل…');

    Msg? watchAi;
    String rid = '';
    for (int i = 0; i < 10 && rid.isEmpty; i++) {
      if (run.cancelled) break;
      rid = await api.activeResponseId(cid);
      if (rid.isEmpty) await Future<void>.delayed(const Duration(milliseconds: 1200));
    }

    if (rid.isEmpty) {
      String last = '';
      for (int i = 0; i < 40; i++) {
        if (run.cancelled) break;
        final List<dynamic> arr = await api.conversationMessages(cid);
        if (api.lastCallFailed) {
          offline = true;
          break;
        }
        final String txt = lastAssistantText(arr);
        if (txt.isNotEmpty && txt != last) {
          last = txt;
          if (watchAi == null) {
            watchAi = Msg(t: MsgType.ai, text: '');
            run.msgs.add(watchAi);
          }
          if (txt.length >= (watchAi.text.length)) watchAi.text = txt;
          _renderRun(run);
        } else if (last.isNotEmpty) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 2500));
      }
      run.streaming = false;
      runs.remove(cid);
      setStatus('');
      await saveMsgsFor(cid, run.msgs);
      await updateConvMeta(cid, run.msgs);
      if (prefs.flag(Prefs.kNotify, true)) {
        Native.notify('✅ الرد خلص', 'افتح التطبيق تشوف النتيجة');
      }
      notifyListeners();
      return;
    }

    for (int i = 0; i < 600; i++) {
      if (run.cancelled) break;
      final Map<String, dynamic>? d = await api.response(cid, rid);
      if (d == null) {
        await Future<void>.delayed(const Duration(milliseconds: 2500));
        continue;
      }
      final List<dynamic> parts = Api.assistantParts(d);
      watchAi = applyParts(run, parts, watchAi);
      final String st = (d['status'] ?? '') as String;
      if (st == 'completed' || st == 'failed' || st == 'cancelled' || st == 'error') break;
      await Future<void>.delayed(const Duration(milliseconds: 2200));
    }

    run.streaming = false;
    runs.remove(cid);
    setStatus('');
    await saveMsgsFor(cid, run.msgs);
    await updateConvMeta(cid, run.msgs);
    if (prefs.flag(Prefs.kNotify, true)) {
      Native.notify('✅ الرد خلص', 'افتح التطبيق تشوف النتيجة');
    }
    notifyListeners();
  }

  String lastAssistantText(List<dynamic> arr) {
    for (int k = arr.length - 1; k >= 0; k--) {
      final dynamic mm = arr[k];
      if (mm is! Map<String, dynamic>) continue;
      if (mm['role'] != 'assistant') continue;
      final List<dynamic>? parts = mm['parts'] as List<dynamic>?;
      final StringBuffer sb = StringBuffer();
      if (parts != null) {
        for (final dynamic po in parts) {
          if (po is Map<String, dynamic> && po['type'] == 'text') {
            sb.write((po['text'] ?? '') as String);
          }
        }
      }
      return sb.toString();
    }
    return '';
  }

  Msg? applyParts(Run run, List<dynamic> parts, Msg? watchAi) {
    bool changed = false;
    for (int k = 0; k < parts.length; k++) {
      final dynamic p = parts[k];
      if (p is! Map<String, dynamic>) continue;
      final String t = (p['type'] ?? '') as String;
      Msg? m = run.parts[k];

      if (t == 'reasoning') {
        final String tx = (p['text'] ?? '') as String;
        if (m == null) {
          m = Msg(t: MsgType.reason, text: '');
          run.parts[k] = m;
          final int at = run.msgs.isEmpty ? 0 : run.msgs.length - (watchAi == null ? 0 : 1);
          run.msgs.insert(at < 0 ? 0 : at, m);
        }
        if (tx != m.text) {
          m.text = tx;
          changed = true;
        }
      } else if (t == 'text') {
        final String tx = (p['text'] ?? '') as String;
        if (m == null) {
          m = Msg(t: MsgType.ai, text: '');
          run.parts[k] = m;
          run.msgs.add(m);
          watchAi = m;
        }
        if (tx != m.text) {
          m.text = tx;
          changed = true;
        }
      } else if (t == 'dynamic-tool') {
        final String state = (p['state'] ?? '') as String;
        final String input = fmt(p['input']);
        final String out = p['output'] == null ? '' : fmt(p['output']);
        final String body = input + (out.isEmpty ? '' : '\n$out');
        if (m == null) {
          m = Msg(t: MsgType.tool, toolName: (p['toolName'] ?? 'أداة') as String);
          run.parts[k] = m;
          run.msgs.add(m);
        }
        m.toolName = (p['toolName'] ?? m.toolName) as String;
        m.state = (state == 'output-available' || state == 'done' || state == 'output-error')
            ? 'تم'
            : 'شغال';
        if (body != m.text) {
          m.text = body;
          changed = true;
        }
      } else if (t == 'data-file-shared') {
        final Map<String, dynamic>? fd = p['data'] as Map<String, dynamic>?;
        if (fd != null && m == null) {
          m = Msg(
            t: MsgType.file,
            fileCid: run.cid,
            fileAid: (fd['artifactId'] ?? '') as String,
            fileName: (fd['filename'] ?? 'ملف') as String,
            fileSize: (fd['sizeBytes'] is num) ? (fd['sizeBytes'] as num).toInt() : 0,
          );
          run.parts[k] = m;
          run.msgs.add(m);
          unawaited(store.recordFile(StoredFile(
            cid: run.cid,
            name: m.fileName,
            aid: m.fileAid,
            size: m.fileSize,
          )));
          changed = true;
        }
      }
    }
    if (changed) _renderRun(run);
    return watchAi;
  }

  String fmt(Object? o) {
    if (o == null) return '';
    if (o is Map<String, dynamic>) {
      final StringBuffer sb = StringBuffer();
      final String cmd = (o['command'] ?? '') as String;
      if (cmd.isNotEmpty) sb.write('\$ $cmd');
      final String stdout = (o['stdout'] ?? '') as String;
      final String stderr = (o['stderr'] ?? '') as String;
      final String content = (o['content'] ?? '') as String;
      final String text = (o['text'] ?? '') as String;
      if (stdout.isNotEmpty) sb.write('${sb.isEmpty ? '' : '\n'}$stdout');
      if (stderr.isNotEmpty) sb.write('${sb.isEmpty ? '' : '\n'}[stderr] $stderr');
      if (content.isNotEmpty) sb.write('${sb.isEmpty ? '' : '\n'}$content');
      if (text.isNotEmpty) sb.write('${sb.isEmpty ? '' : '\n'}$text');
      if (o.containsKey('exit_code')) {
        sb.write('${sb.isEmpty ? '' : '\n'}exit ${o['exit_code']}');
      }
      if (sb.isEmpty) {
        o.forEach((String k, dynamic v) {
          String s = v?.toString() ?? '';
          if (s.length > 2000) s = '${s.substring(0, 2000)}…';
          sb.write('$k: $s\n');
        });
      }
      return sb.toString().trim();
    }
    if (o is List) {
      return o.map(fmt).where((String s) => s.isNotEmpty).join('\n').trim();
    }
    return o.toString();
  }

  // ---------------------------------------------------------------------------
  // Clarify cards
  // ---------------------------------------------------------------------------

  void setClarifyAnswer(Msg m, String qid, String? choice, String? txt) {
    final Map<String, dynamic> a = <String, dynamic>{};
    if (choice != null && choice.isNotEmpty) a['choiceId'] = choice;
    if (txt != null && txt.isNotEmpty) a['text'] = txt;
    m.clarifyAnswers[qid] = a;
  }

  List<String> getClarifyMulti(Msg m, String qid) {
    final dynamic a = m.clarifyAnswers[qid];
    if (a is Map<String, dynamic>) {
      final List<dynamic>? arr = a['choiceIds'] as List<dynamic>?;
      if (arr != null) {
        return arr.map((dynamic e) => e.toString()).where((String s) => s.isNotEmpty).toList();
      }
    }
    return <String>[];
  }

  void setClarifyMulti(Msg m, String qid, List<String> vals) {
    final Map<String, dynamic> a = <String, dynamic>{'choiceIds': vals};
    if (vals.isNotEmpty) a['choiceId'] = vals.first;
    m.clarifyAnswers[qid] = a;
  }

  List<Map<String, dynamic>> clarifyQuestions(Msg m) {
    final Map<String, dynamic>? qs = m.clarifyQs;
    if (qs == null) return <Map<String, dynamic>>[];
    final List<dynamic>? arr = qs['questions'] as List<dynamic>?;
    if (arr != null && arr.isNotEmpty) {
      return arr.whereType<Map<String, dynamic>>().toList();
    }
    if (qs.containsKey('prompt') || qs.containsKey('question')) {
      return <Map<String, dynamic>>[qs];
    }
    return <Map<String, dynamic>>[];
  }

  String? maybeSendClarify(Msg m) {
    if (m.clarifySent || m.clarifyDeclined) return null;
    final List<Map<String, dynamic>> qs = clarifyQuestions(m);
    if (qs.isEmpty) return null;
    int answered = 0;
    for (int i = 0; i < qs.length; i++) {
      final String qid = (qs[i]['id'] ?? 'q$i') as String;
      final dynamic a = m.clarifyAnswers[qid];
      if (a is Map && a.isNotEmpty) answered++;
    }
    if (answered < qs.length) {
      return 'جاوبت $answered من ${qs.length} — كمّل الباقي الأول';
    }
    m.clarifySent = true;
    unawaited(sendClarify(m));
    return null;
  }

  Future<void> sendClarify(Msg m) async {
    final String cid = currentConv?.id ?? '';
    final String rid = m.clarifyReqId;
    if (cid.isEmpty || rid.isEmpty) {
      toast('⚠ مفيش محادثة نشطة');
      return;
    }
    notifyListeners();
    final bool ok = await api.clarify(cid, rid, 'answer', m.clarifyAnswers);
    await saveMsgs();
    notifyListeners();
    if (ok) {
      setStatus('الوكيل بيكمل الشغل…');
      unawaited(resumeListen(cid));
    } else {
      m.clarifySent = false;
      offline = api.lastCallFailed;
      toast(offline ? '⚠ مفيش نت — جرّب تاني' : '⚠ فشل الإرسال');
      notifyListeners();
    }
  }

  Future<void> declineClarify(Msg m) async {
    if (m.clarifySent || m.clarifyDeclined) return;
    m.clarifyDeclined = true;
    final String cid = currentConv?.id ?? '';
    final String rid = m.clarifyReqId;
    notifyListeners();
    if (cid.isEmpty || rid.isEmpty) return;
    final bool ok = await api.clarify(cid, rid, 'decline', null);
    await saveMsgs();
    notifyListeners();
    if (ok) {
      setStatus('الوكيل بيكمل…');
      unawaited(resumeListen(cid));
    } else {
      m.clarifyDeclined = false;
      offline = api.lastCallFailed;
      toast('⚠ مش قادر أتخطى');
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // Attachments
  // ---------------------------------------------------------------------------

  void addAttachments(List<Attachment> list) {
    attachments.addAll(list);
    notifyListeners();
  }

  void removeAttachment(Attachment a) {
    attachments.remove(a);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Files: downloaded copies stay on the device
  // ---------------------------------------------------------------------------

  StoredFile? localFile(String cid, String name) => localFiles['$cid|$name'];

  bool isDownloaded(String cid, String name) {
    final StoredFile? f = localFiles['$cid|$name'];
    if (f == null || f.localPath.isEmpty) return false;
    return File(f.localPath).existsSync();
  }

  String localPathOf(String cid, String name) {
    final StoredFile? f = localFiles['$cid|$name'];
    if (f == null || f.localPath.isEmpty) return '';
    return File(f.localPath).existsSync() ? f.localPath : '';
  }

  /// Every file the app knows about, newest first.
  List<StoredFile> get allFiles {
    final List<StoredFile> out = localFiles.values.toList();
    for (final StoredFile f in out) {
      f.convTitle = findConv(f.cid)?.title ?? f.convTitle;
    }
    out.sort((StoredFile a, StoredFile b) {
      if (a.downloaded != b.downloaded) return a.downloaded ? -1 : 1;
      return b.savedAt.compareTo(a.savedAt);
    });
    return out;
  }

  int get downloadedCount => localFiles.values.where((StoredFile f) => isDownloaded(f.cid, f.name)).length;

  Future<String> resolveFileId(String cid, String name) async {
    if (cid.isEmpty) return '';
    final StoredFile? known = localFiles['$cid|$name'];
    if (known != null && known.aid.isNotEmpty) return known.aid;
    return api.fileId(cid, name);
  }

  Future<File?> download(String cid, String aid, String name,
      {void Function(int done, int total)? onProgress}) async {
    final File? f = await api.downloadTo(api.fileUrl(cid, aid), name, onProgress: onProgress);
    offline = api.lastCallFailed;
    if (f != null) {
      await store.recordFile(StoredFile(
        cid: cid,
        name: name,
        aid: aid,
        size: await f.length(),
        localPath: f.path,
      ));
      localFiles['$cid|$name'] = StoredFile(
        cid: cid,
        name: name,
        aid: aid,
        size: await f.length(),
        localPath: f.path,
        savedAt: DateTime.now().millisecondsSinceEpoch,
      );
      final Conv? c = findConv(cid);
      if (c != null && !c.files.contains(name)) {
        c.files.add(name);
        saveConvs();
      }
      unawaited(Native.saveToDownloads(f.path, name, mimeOf(name)));
      notifyListeners();
    }
    return f;
  }

  String linkFor(String cid, String aid) => api.fileUrl(cid, aid);

  // ---------------------------------------------------------------------------
  // Account actions
  // ---------------------------------------------------------------------------

  Future<LoginResult> login(String pw) async {
    setStatus('بندخل على حسابك…');
    final LoginResult r = await api.login(pw);
    offline = api.lastCallFailed;
    setStatus('');
    if (r.ok) {
      await _afterLogin();
    } else {
      showGate(r.error);
    }
    return r;
  }

  Future<LoginResult> restoreDevice() async {
    setStatus('بندوّر على حساب الجهاز ده…');
    final LoginResult r = await api.restoreByDevice();
    offline = api.lastCallFailed;
    setStatus('');
    if (r.ok) {
      await _afterLogin();
    } else {
      showGate(r.error);
    }
    return r;
  }

  Future<LoginResult> restoreEmail(String pw) async {
    setStatus('بنستعيد الحساب… ممكن تاخد دقيقة');
    final LoginResult r = await api.restoreAccount(pw);
    offline = api.lastCallFailed;
    setStatus('');
    if (r.ok) {
      await _afterLogin();
    } else {
      showGate(r.error);
    }
    return r;
  }

  Future<void> _afterLogin() async {
    await loadCache();
    showHome();
    toast('أهلاً بيك 👋');
    unawaited(syncConversations(false));
  }

  Future<void> logout() async {
    await api.logout();
    convs.clear();
    saveConvs();
    showGate('');
  }

  Future<void> setServer(String s) async {
    await api.setServer(s);
    notifyListeners();
  }

  Future<void> restoreDeleted() async {
    await store.clearDeleted();
    toast('هنجيب المحذوفات…');
    await syncConversations(true);
  }

  // ---------------------------------------------------------------------------
  // Small helpers
  // ---------------------------------------------------------------------------

  int get _now => DateTime.now().millisecondsSinceEpoch;

  bool get isLoggedIn => api.loggedIn;

  String get accountEmail => api.email.isEmpty ? api.user : api.email;

  int get totalFiles => convs.fold<int>(0, (int a, Conv c) => a + c.files.length);

  int get totalApks => convs.fold<int>(
        0,
        (int a, Conv c) => a + c.files.where((String f) => f.toLowerCase().endsWith('.apk')).length,
      );

  int get pendingCount => msgs.where((Msg m) => m.status == MsgStatus.failed).length;
}
