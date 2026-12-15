import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../i18n/tr.dart';
import '../models.dart';
import '../theme.dart';
import 'messages.dart';
import 'widgets.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.state});

  final AppState state;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final ScrollController _scroll = ScrollController();
  bool _showDown = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final bool show = _scroll.hasClients && _scroll.offset > 240;
    if (show != _showDown) setState(() => _showDown = show);
  }

  @override
  Widget build(BuildContext context) {
    final AppState s = widget.state;
    final Palette p = Pal.of(context);
    final Conv? c = s.currentConv;
    final String filter = s.chatFilter;
    final List<Msg> all = s.msgs;
    final List<Msg> list = filter.isEmpty
        ? all
        : all.where((Msg m) {
            final String hay = '${m.text} ${m.toolName}'.toLowerCase();
            return hay.contains(filter);
          }).toList();

    if (list.isEmpty && filter.isEmpty) {
      return EmptyHint(
        emoji: '✨',
        title: tr('محادثة جديدة'),
        body: tr('اكتب طلبك تحت — أو ارفق ملف/صورة وحلّلها.\nبيتبني أي تطبيق ويتبعتلك كـ APK جاهز.'),
      );
    }

    return Stack(
      children: <Widget>[
        Column(
          children: <Widget>[
            if (filter.isNotEmpty)
              Container(
                margin: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 0),
                padding: const EdgeInsetsDirectional.fromSTEB(12, 7, 6, 7),
                decoration: BoxDecoration(
                  color: p.surface2,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: p.line),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.search, size: 14, color: p.muted2),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        tr('عدد النتائج: ${list.length}'),
                        style: TextStyle(color: p.text2, fontSize: 11.5),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        s.chatFilter = '';
                        s.notifyListeners();
                      },
                      icon: Icon(Icons.close, size: 16, color: p.muted2),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: list.isEmpty
                  ? EmptyHint(emoji: '🔍', title: tr('مفيش نتائج'), body: tr('جرّب كلمة تانية'))
                  : ListView.builder(
                      controller: _scroll,
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                      itemCount: list.length,
                      itemBuilder: (BuildContext ctx, int i) {
                        final Msg m = list[list.length - 1 - i];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: MessageRow(
                            msg: m,
                            state: s,
                            streaming: c != null && s.isStreaming(c.id),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
        if (_showDown)
          PositionedDirectional(
            end: 16,
            bottom: 16,
            child: RoundIconButton(
              icon: Icons.keyboard_double_arrow_down,
              size: 44,
              background: p.brand,
              color: p.onBrand,
              onTap: () {
                if (_scroll.hasClients) {
                  _scroll.animateTo(0,
                      duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
                }
              },
            ),
          ),
      ],
    );
  }
}
