import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../i18n/tr.dart';
import '../models.dart';
import '../theme.dart';
import 'chat_page.dart';
import 'dialogs.dart';
import 'files_page.dart';
import 'gate_page.dart';
import 'home_page.dart';
import 'settings_page.dart';
import 'widgets.dart';

class Shell extends StatefulWidget {
  const Shell({super.key, required this.state});

  final AppState state;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  late final TextEditingController _input;
  final ScrollController _chips = ScrollController();
  String? _shownToast;

  static const List<String> _quick = <String>[
    'اعمل لي تطبيق آلة حاسبة بواجهة عربية',
    'حوّل السكربت ده لتطبيق APK',
    'ابعتلي السورس + الـ APK',
  ];

  @override
  void initState() {
    super.initState();
    _input = TextEditingController();
    widget.state.addListener(_onState);
  }

  @override
  void dispose() {
    widget.state.removeListener(_onState);
    _input.dispose();
    _chips.dispose();
    super.dispose();
  }

  void _onState() {
    final String? toast = widget.state.takeToast();
    if (toast == null || toast == _shownToast) return;
    _shownToast = toast;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ScaffoldMessengerState? m = ScaffoldMessenger.maybeOf(context);
      m?.showSnackBar(SnackBar(
        content: Text(tr(toast)),
        duration: const Duration(milliseconds: 2200),
      ));
    });
  }

  Future<void> _pickFiles() async {
    try {
      final List<PlatformFile> files = await FilePicker.pickFiles();
      if (files.isEmpty) return;
      final List<Attachment> list = <Attachment>[];
      for (final PlatformFile f in files) {
        final String path = f.path ?? '';
        if (path.isEmpty) continue;
        list.add(Attachment(
          name: f.name,
          path: path,
          mime: mimeOf(f.name),
          size: f.lengthSync() ?? 0,
        ));
      }
      widget.state.addAttachments(list);
    } catch (e) {
      widget.state.toast('مش قادر أفتح مدير الملفات');
    }
  }

  void _sendOrStop() {
    final AppState s = widget.state;
    final String cid = s.currentConv?.id ?? '';
    if (cid.isNotEmpty && s.isStreaming(cid)) {
      s.stopStream();
      return;
    }
    final String text = _input.text.trim();
    if (text.isEmpty && s.attachments.isEmpty) return;
    _input.clear();
    setState(() {});
    s.send(text);
  }

  @override
  Widget build(BuildContext context) {
    final AppState s = widget.state;
    final Palette p = Pal.of(context);
    final bool inChat = s.view == 'chat';
    final bool showTabs = s.view == 'home' || s.view == 'files' || s.view == 'settings';
    final bool streaming = inChat && s.currentConv != null && s.isStreaming(s.currentConv!.id);

    return PopScope(
      canPop: s.view == 'gate',
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        if (s.view == 'chat' || s.view == 'settings' || s.view == 'files') {
          s.showHome();
        } else {
          SystemNavigatorProxy.exit();
        }
      },
      child: Scaffold(
        backgroundColor: p.bg,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: <Widget>[
              _TopBar(state: s, inChat: inChat),
              if (s.offline) _OfflineBar(state: s),
              if (s.uploading)
                Container(
                  color: p.surface2,
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 6, 18, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(tr(s.uploadText),
                          style: TextStyle(color: p.muted, fontSize: 10.5)),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: s.uploadPct / 100,
                          minHeight: 6,
                          backgroundColor: p.surface3,
                          valueColor: AlwaysStoppedAnimation<Color>(p.brand),
                        ),
                      ),
                    ],
                  ),
                ),
              if (s.status.isNotEmpty)
                Container(
                  width: double.infinity,
                  color: p.surface2,
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 9, 14, 9),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(strokeWidth: 1.6, color: p.brand),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          tr(s.status),
                          style: TextStyle(color: p.text2, fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(child: _body(s)),
              if (inChat) _composer(s, p, streaming),
              if (showTabs) _tabBar(s, p),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(AppState s) {
    switch (s.view) {
      case 'gate':
        return GatePage(state: s);
      case 'home':
        return HomePage(state: s);
      case 'chat':
        return ChatPage(state: s);
      case 'files':
        return FilesPage(state: s);
      case 'settings':
        return SettingsPage(state: s);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _composer(AppState s, Palette p, bool streaming) {
    final bool canSend = _input.text.trim().isNotEmpty || s.attachments.isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: p.bg2,
        border: Border(top: BorderSide(color: p.line)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 10, 8),
      child: Column(
        children: <Widget>[
          if (s.attachments.isNotEmpty)
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 6),
                itemCount: s.attachments.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (BuildContext ctx, int i) {
                  final Attachment a = s.attachments[i];
                  return Container(
                    padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 8, 6),
                    decoration: BoxDecoration(
                      color: p.surface2,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: p.line),
                    ),
                    child: Row(
                      children: <Widget>[
                        Text('📎 ${clip(a.name, 18)}',
                            style: TextStyle(color: p.muted, fontSize: 11.5)),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () => s.removeAttachment(a),
                          child: const Text('✕', style: TextStyle(color: kDanger, fontSize: 12)),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          SizedBox(
            height: 32,
            child: ListView.separated(
              controller: _chips,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(bottom: 7),
              itemCount: _quick.length,
              separatorBuilder: (_, _) => const SizedBox(width: 7),
              itemBuilder: (BuildContext ctx, int i) {
                return GestureDetector(
                  onTap: () {
                    _input.text = tr(_quick[i]);
                    _input.selection = TextSelection.fromPosition(
                      TextPosition(offset: _input.text.length),
                    );
                    setState(() {});
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                    decoration: BoxDecoration(
                      color: p.surface2,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: p.line),
                    ),
                    child: Text(
                      tr(_quick[i]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.muted, fontSize: 11),
                    ),
                  ),
                );
              },
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              RoundIconButton(
                icon: Icons.attach_file,
                size: 42,
                iconSize: 19,
                background: p.surface2,
                border: p.line,
                onTap: _pickFiles,
                tooltip: tr('إرفاق'),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Container(
                  constraints: const BoxConstraints(minHeight: 42),
                  decoration: BoxDecoration(
                    color: p.surface2,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.line),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 7,
                    textInputAction: TextInputAction.newline,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(color: p.text, fontSize: 14.5),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      hintText: tr('اكتب طلبك…'),
                      hintStyle: TextStyle(color: p.muted2, fontSize: 14.5),
                      contentPadding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Material(
                color: streaming ? kDanger : p.brand,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: (streaming || canSend) ? _sendOrStop : null,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Icon(
                      streaming ? Icons.stop_rounded : Icons.arrow_upward_rounded,
                      size: 22,
                      color: streaming || canSend ? p.onBrand : p.onBrand.withValues(alpha: 0.5),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tabBar(AppState s, Palette p) {
    return Container(
      decoration: BoxDecoration(
        color: p.bg2,
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: Row(
            children: <Widget>[
              _TabItem(
                icon: Icons.chat_bubble_outline_rounded,
                label: tr('المحادثات'),
                active: s.view == 'home',
                onTap: s.showHome,
              ),
              _TabItem(
                icon: Icons.folder_outlined,
                label: tr('الملفات'),
                active: s.view == 'files',
                onTap: s.showFiles,
              ),
              _TabItem(
                icon: Icons.settings_outlined,
                label: tr('الإعدادات'),
                active: s.view == 'settings',
                onTap: s.showSettings,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OfflineBar extends StatelessWidget {
  const _OfflineBar({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: kAmber.withValues(alpha: 0.14),
      child: InkWell(
        onTap: () => state.syncConversations(true),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 12, 8),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: kAmber.withValues(alpha: 0.35))),
          ),
          child: Row(
            children: <Widget>[
              const Icon(Icons.cloud_off, size: 14, color: kAmber),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr('مفيش نت — بتشوف النسخة المحفوظة على الجهاز'),
                  style: const TextStyle(color: kAmber, fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
              ),
              const Icon(Icons.refresh, size: 15, color: kAmber),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    final Color c = active ? p.brand : p.muted2;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, size: 22, color: c),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: c,
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.state, required this.inChat});

  final AppState state;
  final bool inChat;

  String _title(AppState s) {
    switch (s.view) {
      case 'gate':
        return AppState.appName;
      case 'home':
        return AppState.appName;
      case 'chat':
        final String t = s.currentConv?.title ?? '';
        return t.isEmpty ? tr('محادثة') : t;
      case 'files':
        return tr('📦 الملفات');
      case 'settings':
        return tr('⚙️ الإعدادات');
      default:
        return AppState.appName;
    }
  }

  String _subtitle(AppState s) {
    switch (s.view) {
      case 'gate':
        return tr('الدخول مطلوب');
      case 'files':
        return tr('كل الملفات اللي وصلتك');
      case 'settings':
        return '${tr('النسخة')} ${s.version}';
      default:
        return s.accountEmail;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState s = state;
    final Palette p = Pal.of(context);
    return Container(
      color: p.bg2,
      constraints: const BoxConstraints(minHeight: 58),
      padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 6, 6),
      child: Row(
        children: <Widget>[
          if (inChat)
            RoundIconButton(
              icon: Icons.arrow_back,
              onTap: s.showHome,
              color: p.text,
              tooltip: tr('رجوع'),
            )
          else
            const SizedBox(width: 6),
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(6, 0, 4, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    _title(s),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.text,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (_subtitle(s).isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Text(
                        _subtitle(s),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.muted2, fontSize: 10.5),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (s.view == 'home')
            RoundIconButton(
              icon: Icons.sync,
              onTap: () => s.syncConversations(true),
              color: p.text2,
              tooltip: tr('مزامنة'),
            ),
          if (inChat)
            RoundIconButton(
              icon: Icons.more_horiz,
              onTap: () {
                final Conv? c = s.currentConv;
                if (c != null) showConvOptions(context, s, c);
              },
              color: p.text2,
              tooltip: tr('خيارات المحادثة'),
            ),
          if (s.view != 'gate' && !inChat)
            RoundIconButton(
              icon: Icons.more_horiz,
              onTap: () => _openMenu(context, s),
              color: p.text2,
              tooltip: tr('خيارات'),
            ),
        ],
      ),
    );
  }

  Future<void> _openMenu(BuildContext context, AppState s) async {
    final Palette p = Pal.of(context);
    final List<String> items = <String>[
      if (s.view != 'home') tr('🏠 المحادثات'),
      if (s.view != 'files') tr('📦 الملفات'),
      if (s.view != 'settings') tr('⚙️ الإعدادات'),
      tr('➕ محادثة جديدة'),
      tr('☁️ مزامنة الآن'),
      tr('📱 استعادة من الجهاز'),
      tr('🚪 خروج'),
    ];
    final int? picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: p.surface,
      showDragHandle: true,
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (int i = 0; i < items.length; i++)
              ListTile(
                dense: true,
                title: Text(items[i], style: TextStyle(color: p.text, fontSize: 13.5)),
                onTap: () => Navigator.of(ctx).pop(i),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null) return;
    final String label = items[picked];
    if (label == tr('🏠 المحادثات')) {
      s.showHome();
    } else if (label == tr('📦 الملفات')) {
      s.showFiles();
    } else if (label == tr('⚙️ الإعدادات')) {
      s.showSettings();
    } else if (label == tr('➕ محادثة جديدة')) {
      await s.newChat();
    } else if (label == tr('☁️ مزامنة الآن')) {
      await s.syncConversations(true);
    } else if (label == tr('📱 استعادة من الجهاز')) {
      await s.restoreDevice();
    } else if (label == tr('🚪 خروج')) {
      SystemNavigatorProxy.exit();
    }
  }
}

/// Small indirection so the widget layer never imports services directly.
class SystemNavigatorProxy {
  static void exit() {
    SystemNavigator.pop();
  }
}
