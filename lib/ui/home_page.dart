import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../i18n/tr.dart';
import '../models.dart';
import '../theme.dart';
import 'dialogs.dart';
import 'widgets.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.state});

  final AppState state;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: widget.state.search);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppState s = widget.state;
    final Palette p = Pal.of(context);
    final List<Conv> list = s.visibleConvs();
    final bool reallyEmpty = s.convs.isEmpty;
    final bool filteredOut = !reallyEmpty && list.isEmpty;

    return Stack(
      children: <Widget>[
        Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 9),
              child: Container(
                decoration: BoxDecoration(
                  color: p.surface2,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.line),
                ),
                padding: const EdgeInsetsDirectional.only(start: 13, end: 7),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.search, size: 18, color: p.muted2),
                    const SizedBox(width: 9),
                    Expanded(
                      child: TextField(
                        controller: _search,
                        onChanged: s.setSearch,
                        style: TextStyle(color: p.text, fontSize: 14),
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: tr('ابحث في محادثاتك…'),
                          hintStyle: TextStyle(color: p.muted2, fontSize: 14),
                          contentPadding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                    if (_search.text.isNotEmpty)
                      IconButton(
                        onPressed: () {
                          _search.clear();
                          s.setSearch('');
                        },
                        icon: Icon(Icons.close, size: 18, color: p.muted2),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 10),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _QuickAction(
                      label: tr('＋ محادثة جديدة'),
                      primary: true,
                      onTap: () => s.newChat(),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: _QuickAction(
                      label: tr('☁️ مزامنة'),
                      onTap: () => s.syncConversations(true),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: _QuickAction(
                      label: tr('📦 الملفات'),
                      onTap: s.showFiles,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 14, 10),
              child: Row(
                children: <Widget>[
                  Pill(tr('💬 ${s.convs.length} محادثة')),
                  const SizedBox(width: 6),
                  Pill(tr('📦 ${s.totalFiles} ملف')),
                  if (s.totalApks > 0) ...<Widget>[
                    const SizedBox(width: 6),
                    Pill(
                      tr('📱 ${s.totalApks} APK'),
                      color: p.brand,
                      background: p.brand.withValues(alpha: 0.12),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: (reallyEmpty || filteredOut)
                  ? EmptyHint(
                      emoji: '🤖',
                      title: reallyEmpty ? tr('ابدأ أول محادثة') : tr('مفيش نتائج'),
                      body: reallyEmpty
                          ? tr('اضغط ＋ واطلب أي تطبيق — الوكيل يبنيه ويبعتلك الـ APK.\nكل محادثة وملفاتها بتتحفظ في حسابك تلقائي.')
                          : tr('جرّب كلمة تانية في البحث'),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 1, 12, 96),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (BuildContext ctx, int i) => _ConvTile(
                        conv: list[i],
                        state: s,
                        onTap: () => s.openChat(list[i]),
                        onOptions: () => showConvOptions(context, s, list[i]),
                        onDelete: () => confirmDeleteConv(context, s, list[i]),
                      ),
                    ),
            ),
          ],
        ),
        PositionedDirectional(
          end: 16,
          bottom: 16,
          child: FloatingActionButton(
            onPressed: () => s.newChat(),
            backgroundColor: p.brand,
            foregroundColor: p.onBrand,
            elevation: 8,
            child: const Icon(Icons.add, size: 28),
          ),
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.label, this.onTap, this.primary = false});

  final String label;
  final VoidCallback? onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    return SizedBox(
      height: 44,
      child: Material(
        color: primary ? p.brand : p.surface2,
        borderRadius: BorderRadius.circular(13),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: primary ? Colors.transparent : p.line2),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: primary ? p.onBrand : p.text,
                fontSize: 12.5,
                fontWeight: primary ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConvTile extends StatelessWidget {
  const _ConvTile({
    required this.conv,
    required this.state,
    required this.onTap,
    required this.onOptions,
    required this.onDelete,
  });

  final Conv conv;
  final AppState state;
  final VoidCallback onTap;
  final VoidCallback onOptions;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    final String snippet = conv.snippet.isNotEmpty
        ? conv.snippet
        : (conv.msgCount > 0 ? tr('محفوظة في حسابك — اضغط للفتح') : tr('محادثة فاضية — اضغط للفتح'));

    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onOptions,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: conv.pinned ? p.brand.withValues(alpha: 0.5) : p.line),
          ),
          padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 10, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: p.surface2,
                  shape: BoxShape.circle,
                  border: Border.all(color: p.line2),
                ),
                alignment: Alignment.center,
                child: Text(conv.hasApk ? '📱' : '💬', style: const TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            conv.title.isEmpty ? tr('محادثة جديدة') : conv.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.text,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (conv.pinned)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(start: 4),
                            child: Icon(Icons.push_pin, size: 13, color: p.brand),
                          ),
                        const SizedBox(width: 6),
                        Text(whenOf(conv.updated), style: TextStyle(color: p.muted2, fontSize: 10.5)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      snippet,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.muted, fontSize: 12, height: 1.4),
                    ),
                    if (conv.msgCount > 0 || conv.files.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: <Widget>[
                            if (conv.msgCount > 0)
                              Pill(tr('${conv.msgCount} رسالة'), fontSize: 9.5),
                            if (conv.files.isNotEmpty)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(start: 6),
                                child: Pill(tr('📦 ${conv.files.length} ملف'), fontSize: 9.5),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onDelete,
                icon: Icon(Icons.delete_outline, size: 18, color: p.muted2),
                visualDensity: VisualDensity.compact,
                tooltip: tr('حذف'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
