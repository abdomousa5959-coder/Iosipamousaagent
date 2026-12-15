import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../i18n/tr.dart';
import '../models.dart';
import '../prefs.dart';
import '../theme.dart';
import 'widgets.dart';

Future<void> showConvOptions(BuildContext context, AppState s, Conv c) async {
  final Palette p = Pal.of(context);
  final List<String> items = <String>[
    tr('📂 فتح المحادثة'),
    c.pinned ? tr('📍 إلغاء التثبيت') : tr('📌 تثبيت في الأعلى'),
    tr('✏️ إعادة تسمية'),
    tr('📜 استعراض من السيرفر'),
    tr('💾 تصدير كملف نصي'),
    tr('📋 نسخ آخر رد'),
    tr('🔍 بحث داخل المحادثة'),
    tr('🔗 نسخ المعرف'),
    tr('🗑 حذف'),
  ];
  final int? which = await showModalBottomSheet<int>(
    context: context,
    backgroundColor: p.surface,
    showDragHandle: true,
    builder: (BuildContext ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(18, 0, 18, 8),
            child: Text(
              c.title.isEmpty ? tr('محادثة') : c.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.text, fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          for (int i = 0; i < items.length; i++)
            ListTile(
              dense: true,
              title: Text(
                items[i],
                style: TextStyle(
                  color: i == items.length - 1 ? kDanger : p.text,
                  fontSize: 13.5,
                ),
              ),
              onTap: () => Navigator.of(ctx).pop(i),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (which == null) return;
  if (!context.mounted) return;
  switch (which) {
    case 0:
      await s.openChat(c);
      break;
    case 1:
      s.togglePin(c);
      break;
    case 2:
      await showRenameDialog(context, s, c);
      break;
    case 3:
      await s.replayConv(c);
      break;
    case 4:
      await s.exportConv(c);
      break;
    case 5:
      s.copyLastReply(c);
      break;
    case 6:
      await showSearchInChat(context, s, c);
      break;
    case 7:
      s.copyText(c.id);
      break;
    case 8:
      await confirmDeleteConv(context, s, c);
      break;
  }
}

Future<void> showRenameDialog(BuildContext context, AppState s, Conv c) async {
  final TextEditingController ctrl = TextEditingController(text: c.title);
  await showDialog<void>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text(tr('إعادة تسمية')),
      content: AppField(controller: ctrl, hint: tr('اسم المحادثة')),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr('إلغاء'))),
        TextButton(
          onPressed: () {
            s.renameConv(c, ctrl.text);
            Navigator.of(ctx).pop();
          },
          child: Text(tr('حفظ')),
        ),
      ],
    ),
  );
}

Future<void> confirmDeleteConv(BuildContext context, AppState s, Conv c) async {
  final bool? ok = await showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text(tr('🗑 حذف المحادثة؟')),
      content: Text(
        '${c.title.isEmpty ? tr('محادثة') : c.title}\n\n'
        '${tr('هتتشال من الجهاز.\nلسه محفوظة في حسابك على السيرفر.\nتقدر ترجّعها من الإعدادات ← استرجاع المحذوفات.')}',
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('إلغاء'))),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(tr('🗑 حذف'), style: const TextStyle(color: kDanger)),
        ),
      ],
    ),
  );
  if (ok == true) await s.deleteConv(c);
}

Future<void> showSearchInChat(BuildContext context, AppState s, Conv c) async {
  final TextEditingController ctrl = TextEditingController();
  await showDialog<void>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text(tr('🔍 بحث داخل المحادثة')),
      content: AppField(controller: ctrl, hint: tr('اكتب كلمة…')),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr('إلغاء'))),
        TextButton(
          onPressed: () {
            final String q = ctrl.text.trim().toLowerCase();
            Navigator.of(ctx).pop();
            if (q.isEmpty) return;
            s.chatFilter = q;
            if (c.id != (s.currentConv?.id ?? '')) {
              s.openChat(c).then((_) {
                s.chatFilter = q;
                s.notifyListeners();
              });
            } else {
              s.notifyListeners();
            }
          },
          child: Text(tr('بحث')),
        ),
      ],
    ),
  );
}

Future<void> showThemePicker(BuildContext context, AppState s) async {
  final Palette p = Pal.of(context);
  final int cur = kThemeCodes.indexOf(s.theme);
  await showDialog<void>(
    context: context,
    builder: (BuildContext ctx) => SimpleDialog(
      title: Text(tr('🎨 الثيم'), style: TextStyle(color: p.text, fontSize: 16)),
      children: <Widget>[
        for (int i = 0; i < kThemeCodes.length; i++)
          ListTile(
            dense: true,
            title: Text(
              tr(kThemeNames[i]),
              style: TextStyle(color: p.text, fontSize: 13.5),
            ),
            trailing: (cur < 0 ? 0 : cur) == i
                ? Icon(Icons.check_circle, size: 18, color: p.brand)
                : null,
            onTap: () {
              s.setTheme(kThemeCodes[i]);
              Navigator.of(ctx).pop();
            },
          ),
      ],
    ),
  );
}

Future<void> showLanguagePicker(BuildContext context, AppState s) async {
  final Palette p = Pal.of(context);
  final int cur = kLangCodes.indexOf(s.lang);
  await showDialog<void>(
    context: context,
    builder: (BuildContext ctx) => SimpleDialog(
      title: Text('${tr('لغة التطبيق')} / App language',
          style: TextStyle(color: p.text, fontSize: 16)),
      children: <Widget>[
        for (int i = 0; i < kLangCodes.length; i++)
          ListTile(
            dense: true,
            title: Text(
              kLangNames[i],
              style: TextStyle(color: p.text, fontSize: 13.5),
            ),
            trailing: (cur < 0 ? 0 : cur) == i
                ? Icon(Icons.check_circle, size: 18, color: p.brand)
                : null,
            onTap: () {
              s.setLang(kLangCodes[i]);
              Navigator.of(ctx).pop();
              s.toast('Language: ${kLangNames[i]}');
            },
          ),
      ],
    ),
  );
}

Future<void> showErrorLog(BuildContext context, AppState s) async {
  final String log = await ErrorLog.read();
  if (!context.mounted) return;
  final Palette p = Pal.of(context);
  await showDialog<void>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text(tr('🐞 سجل الأخطاء')),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: SelectableText(
            log.isEmpty ? tr('(مفيش أخطاء مسجلة — كل حاجة تمام)') : log,
            style: TextStyle(color: p.muted, fontSize: 10.5, fontFamily: 'monospace'),
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () async {
            await ErrorLog.clear();
            if (ctx.mounted) Navigator.of(ctx).pop();
            s.toast('اتمسح');
          },
          child: Text(tr('مسح السجل')),
        ),
        TextButton(
          onPressed: () {
            s.copyText(log);
            Navigator.of(ctx).pop();
          },
          child: Text(tr('نسخ')),
        ),
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr('إغلاق'))),
      ],
    ),
  );
}

Future<void> showAbout(BuildContext context, AppState s) async {
  final Palette p = Pal.of(context);
  await showDialog<void>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text('Mode Agent ${s.version}'),
      content: Text(
        '${tr('واجهة Flutter أصلية — نفس وظايف النسخة القديمة بالكامل.')}\n\n'
        '${tr('السيرفر')}: ${s.api.server}\n\n'
        '${tr('كل الميزات محفوظة: محادثات · ملفات · مرفقات · APKs · استعادة الحساب · مزامنة.')}',
        style: TextStyle(color: p.text2, fontSize: 12.5, height: 1.6),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr('تمام'))),
      ],
    ),
  );
}

/// Opens a file that is already on the device, with no network involved.
Future<void> openLocalFile(BuildContext context, AppState s, String path, String name) async {
  if (path.isEmpty) {
    s.toast('الملف مش على الجهاز');
    return;
  }
  final bool apk = name.toLowerCase().endsWith('.apk');
  final OpenResult res = apk
      ? await OpenFilex.open(path, type: 'application/vnd.android.package-archive')
      : await OpenFilex.open(path);
  if (res.type != ResultType.done) s.toast('⚠ ${res.message}');
}

/// Shows live download progress, then offers install/open for the file.
Future<void> showDownloadDialog(
  BuildContext context,
  AppState s, {
  required String cid,
  required String aid,
  required String name,
  bool installAfter = false,
}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (BuildContext ctx) => _DownloadDialog(
      state: s,
      cid: cid,
      aid: aid,
      name: name,
      installAfter: installAfter,
    ),
  );
}

class _DownloadDialog extends StatefulWidget {
  const _DownloadDialog({
    required this.state,
    required this.cid,
    required this.aid,
    required this.name,
    required this.installAfter,
  });

  final AppState state;
  final String cid;
  final String aid;
  final String name;
  final bool installAfter;

  @override
  State<_DownloadDialog> createState() => _DownloadDialogState();
}

class _DownloadDialogState extends State<_DownloadDialog> {
  double _pct = 0;
  String _label = '';
  String _path = '';
  String _link = '';
  File? _file;
  bool _failed = false;
  bool _done = false;

  bool get _isApk => widget.name.toLowerCase().endsWith('.apk');

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    String aid = widget.aid;
    if (aid.isEmpty) {
      aid = await widget.state.resolveFileId(widget.cid, widget.name);
      if (aid.isEmpty) {
        setState(() {
          _failed = true;
          _label = tr('⚠ مش لاقي الملف على السيرفر');
        });
        return;
      }
    }
    _link = widget.state.linkFor(widget.cid, aid);
    final File? f = await widget.state.download(
      widget.cid,
      aid,
      widget.name,
      onProgress: (int done, int total) {
        if (!mounted) return;
        setState(() {
          _pct = total > 0 ? done / total : 0;
          _label = total > 0
              ? '${(done * 100 ~/ total)}%   ·   ${humanSize(done)} / ${humanSize(total)}'
              : humanSize(done);
        });
      },
    );
    if (!mounted) return;
    if (f == null) {
      setState(() {
        _failed = true;
        _label = tr('⚠ فشل التحميل — جرّب تاني');
      });
      return;
    }
    setState(() {
      _file = f;
      _done = true;
      _pct = 1;
      _path = f.path;
      _label = tr('✅ اكتمل التحميل');
    });
  }

  Future<void> _open() async {
    final File? f = _file;
    if (f == null) return;
    if (_isApk || widget.installAfter) {
      final OpenResult res = await OpenFilex.open(f.path, type: 'application/vnd.android.package-archive');
      if (res.type != ResultType.done && mounted) {
        widget.state.toast('⚠ ${res.message}');
      }
    } else {
      final OpenResult res = await OpenFilex.open(f.path);
      if (res.type != ResultType.done && mounted) {
        widget.state.toast('⚠ ${res.message}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    return AlertDialog(
      title: Row(
        children: <Widget>[
          Text(fileIcon(widget.name), style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.text, fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: _failed ? 0 : _pct,
              minHeight: 8,
              backgroundColor: p.surface3,
              valueColor: AlwaysStoppedAnimation<Color>(_failed ? kDanger : p.brand),
            ),
          ),
          const SizedBox(height: 10),
          Text(_label, style: TextStyle(color: p.muted, fontSize: 11.5)),
          if (_path.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            SelectableText(
              '📁 $_path',
              style: TextStyle(color: p.muted2, fontSize: 10.5),
            ),
          ],
          if (_link.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            InkWell(
              onTap: () => widget.state.copyText(_link),
              child: Text(
                '🔗 $_link',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.brand, fontSize: 10),
              ),
            ),
          ],
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () async {
            final File? f = _file;
            if (f == null) return;
            try {
              await SharePlus.instance.share(ShareParams(
                files: <XFile>[XFile(f.path)],
                text: widget.name,
              ));
            } catch (_) {}
          },
          child: Text(tr('مشاركة')),
        ),
        if (_done)
          TextButton(
            onPressed: _open,
            child: Text(
              (_isApk || widget.installAfter) ? tr('تثبيت') : tr('فتح'),
              style: TextStyle(color: p.brand, fontWeight: FontWeight.w700),
            ),
          ),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('إخفاء'))),
      ],
    );
  }
}
