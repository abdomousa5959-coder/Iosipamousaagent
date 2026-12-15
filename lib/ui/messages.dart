import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../i18n/tr.dart';
import '../models.dart';
import '../theme.dart';
import 'dialogs.dart';
import 'widgets.dart';

/// One row of the chat transcript.
class MessageRow extends StatelessWidget {
  const MessageRow({super.key, required this.msg, required this.state, required this.streaming});

  final Msg msg;
  final AppState state;
  final bool streaming;

  @override
  Widget build(BuildContext context) {
    switch (msg.t) {
      case MsgType.user:
        return _Bubble(msg: msg, mine: true, state: state);
      case MsgType.ai:
        return _Bubble(msg: msg, mine: false, showTyping: msg.text.trim().isEmpty && streaming);
      case MsgType.reason:
        return _ReasonCard(msg: msg, state: state);
      case MsgType.tool:
        return _ToolCard(msg: msg, state: state);
      case MsgType.file:
        return FileCard(msg: msg, state: state);
      case MsgType.clarify:
        return ClarifyCard(msg: msg, state: state);
      default:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Center(
            child: Text(
              tr(msg.text),
              textAlign: TextAlign.center,
              style: TextStyle(color: Pal.of(context).muted2, fontSize: 11.5, height: 1.5),
            ),
          ),
        );
    }
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.msg, required this.mine, this.showTyping = false, this.state});

  final Msg msg;
  final bool mine;
  final bool showTyping;
  final AppState? state;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    final Widget body = showTyping
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 1.6, color: p.brand),
              ),
              const SizedBox(width: 8),
              Text(tr('بيفكر…'), style: TextStyle(color: p.muted2, fontSize: 12)),
            ],
          )
        : SelectableText(
            msg.text,
            style: TextStyle(
              color: mine ? p.text : p.text,
              fontSize: 14,
              height: 1.55,
            ),
          );

    final AppState? st = state;
    final Widget? stateRow = (mine && st != null) ? _DeliveryState(msg: msg, state: st) : null;

    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.84,
        ),
        margin: EdgeInsetsDirectional.only(
          start: mine ? 34 : 0,
          end: mine ? 0 : 34,
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(13, 10, 13, 9),
        decoration: BoxDecoration(
          color: mine ? p.bubbleUser : p.bubbleAi,
          borderRadius: BorderRadiusDirectional.only(
            topStart: const Radius.circular(16),
            topEnd: const Radius.circular(16),
            bottomStart: Radius.circular(mine ? 16 : 5),
            bottomEnd: Radius.circular(mine ? 5 : 16),
          ),
          border: Border.all(color: mine ? p.bubbleUserLine : p.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            body,
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  clockOf(msg.ts),
                  style: TextStyle(color: p.muted2, fontSize: 9.5),
                ),
                if (stateRow != null) ...<Widget>[const SizedBox(width: 6), stateRow],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Pending / failed marker on a message the user wrote, with a retry.
class _DeliveryState extends StatelessWidget {
  const _DeliveryState({required this.msg, required this.state});

  final Msg msg;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    if (msg.status == MsgStatus.failed) {
      return InkWell(
        onTap: () => state.retryMessage(msg),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.error_outline, size: 11, color: kDanger),
            const SizedBox(width: 3),
            Text(
              tr('لم يتم الإرسال — إعادة المحاولة'),
              style: const TextStyle(color: kDanger, fontSize: 9.5, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      );
    }
    if (msg.status == MsgStatus.pending) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.schedule, size: 11, color: p.muted2),
          const SizedBox(width: 3),
          Text(tr('بيتبعت…'), style: TextStyle(color: p.muted2, fontSize: 9.5)),
        ],
      );
    }
    return const SizedBox.shrink();
  }
}

class _ReasonCard extends StatelessWidget {
  const _ReasonCard({required this.msg, required this.state});

  final Msg msg;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: InkWell(
        onTap: () {
          msg.expanded = !msg.expanded;
          state.notifyListeners();
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.86),
          padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 12, 9),
          decoration: BoxDecoration(
            color: p.surface2.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Text('🧠', style: TextStyle(fontSize: 11)),
                  const SizedBox(width: 5),
                  Text(
                    tr('تفكير الوكيل'),
                    style: TextStyle(color: p.muted2, fontSize: 10.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 5),
                  Icon(
                    msg.expanded ? Icons.expand_less : Icons.expand_more,
                    size: 14,
                    color: p.muted2,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                msg.text,
                maxLines: msg.expanded ? 400 : 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.muted,
                  fontSize: 11.5,
                  height: 1.5,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({required this.msg, required this.state});

  final Msg msg;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    final bool ok = msg.state == 'تم';
    final bool long = msg.text.length > 220;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text('🔧', style: TextStyle(fontSize: 12)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  msg.toolName.isEmpty ? tr('أداة') : msg.toolName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.text, fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              Pill(
                tr(msg.state),
                color: ok ? p.brand : kAmber,
                background: (ok ? p.brand : kAmber).withValues(alpha: 0.12),
                fontSize: 9.5,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              ),
            ],
          ),
          if (msg.text.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 7),
            Text(
              msg.text,
              maxLines: msg.expanded ? 400 : 6,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: p.muted,
                fontSize: 10.5,
                height: 1.45,
                fontFamily: 'monospace',
              ),
            ),
            if (long)
              GestureDetector(
                onTap: () {
                  msg.expanded = !msg.expanded;
                  state.notifyListeners();
                },
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    msg.expanded ? tr('طيّ ▴') : tr('عرض الكل ▾'),
                    style: TextStyle(color: p.brand, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// File card inside the transcript.
class FileCard extends StatelessWidget {
  const FileCard({super.key, required this.msg, required this.state});

  final Msg msg;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    final bool apk = msg.fileName.toLowerCase().endsWith('.apk');
    final String cid = msg.fileCid.isNotEmpty ? msg.fileCid : (state.currentConv?.id ?? '');
    final String local = state.localPathOf(cid, msg.fileName);
    final bool saved = local.isNotEmpty;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: p.surface2,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.line2),
                ),
                alignment: Alignment.center,
                child: Text(fileIcon(msg.fileName), style: const TextStyle(fontSize: 17)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      msg.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.text, fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: <Widget>[
                        Text(
                          msg.fileSize > 0 ? humanSize(msg.fileSize) : tr('جاهز للتحميل'),
                          style: TextStyle(color: p.muted2, fontSize: 10.5),
                        ),
                        if (saved) ...<Widget>[
                          const SizedBox(width: 6),
                          Pill(
                            tr('محفوظ على الجهاز ✓'),
                            color: p.brand,
                            background: p.brand.withValues(alpha: 0.12),
                            fontSize: 9,
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: <Widget>[
              if (saved)
                _CardAction(
                  label: apk ? tr('تثبيت') : tr('فتح'),
                  icon: apk ? Icons.android : Icons.open_in_new,
                  primary: true,
                  onTap: () => openLocalFile(context, state, local, msg.fileName),
                )
              else
                _CardAction(
                  label: tr('تحميل'),
                  icon: Icons.download_rounded,
                  onTap: () => showDownloadDialog(
                    context,
                    state,
                    cid: cid,
                    aid: msg.fileAid,
                    name: msg.fileName,
                    installAfter: apk,
                  ),
                ),
              if (saved && apk) ...<Widget>[
                const SizedBox(width: 8),
                _CardAction(
                  label: tr('تحميل تاني'),
                  icon: Icons.refresh,
                  onTap: () => showDownloadDialog(
                    context,
                    state,
                    cid: cid,
                    aid: msg.fileAid,
                    name: msg.fileName,
                    installAfter: true,
                  ),
                ),
              ],
              const SizedBox(width: 8),
              _CardAction(
                label: tr('نسخ الرابط'),
                icon: Icons.link,
                onTap: () {
                  if (cid.isEmpty || msg.fileAid.isEmpty) {
                    state.toast('الرابط مش متاح للملف ده');
                    return;
                  }
                  state.copyText(state.linkFor(cid, msg.fileAid));
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CardAction extends StatelessWidget {
  const _CardAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    return Material(
      color: primary ? p.brand.withValues(alpha: 0.16) : p.surface2,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: primary ? p.brand.withValues(alpha: 0.5) : p.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 13, color: primary ? p.brand : p.text2),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: primary ? p.brand : p.text2,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The agent's multiple-choice question card.
class ClarifyCard extends StatefulWidget {
  const ClarifyCard({super.key, required this.msg, required this.state});

  final Msg msg;
  final AppState state;

  @override
  State<ClarifyCard> createState() => _ClarifyCardState();
}

class _ClarifyCardState extends State<ClarifyCard> {
  final Map<String, TextEditingController> _controllers = <String, TextEditingController>{};

  @override
  void dispose() {
    for (final TextEditingController c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(String qid, String initial) {
    return _controllers.putIfAbsent(qid, () => TextEditingController(text: initial));
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    final Msg m = widget.msg;
    final AppState s = widget.state;
    final bool done = m.clarifySent || m.clarifyDeclined;
    final List<Map<String, dynamic>> qs = s.clarifyQuestions(m);

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(13, 12, 13, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.brand.withValues(alpha: done ? 0.25 : 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text('❓', style: TextStyle(fontSize: 13)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  done
                      ? (m.clarifyDeclined ? tr('اتجاهل السؤال') : tr('تم إرسال إجابتك ✅'))
                      : tr('الوكيل عايز يتأكد من حاجة'),
                  style: TextStyle(color: p.text, fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            done ? tr('الوكيل بيكمّل الشغل دلوقتي…') : tr('جاوب على كل الأسئلة وبعدها اضغط «إرسال الإجابات»'),
            style: TextStyle(color: p.muted2, fontSize: 10.5, height: 1.4),
          ),
          if (qs.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                tr('الوكيل عايز يكمّل — اكتب رسالتك أو انتظر'),
                style: TextStyle(color: p.muted2, fontSize: 11.5),
              ),
            ),
          for (int i = 0; i < qs.length; i++) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              (qs[i]['prompt'] ?? qs[i]['question'] ?? 'سؤال').toString(),
              style: TextStyle(color: p.text, fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.4),
            ),
            const SizedBox(height: 7),
            ..._buildQuestion(p, s, m, qs[i], 'q$i', done),
          ],
          if (!done && qs.isNotEmpty) ...<Widget>[
            const SizedBox(height: 11),
            BrandButton(
              label: tr('▶ إرسال الإجابات'),
              height: 42,
              onTap: () {
                final String? err = s.maybeSendClarify(m);
                if (err != null) {
                  s.toast(err);
                  s.notifyListeners();
                }
              },
            ),
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                onPressed: () => s.declineClarify(m),
                child: Text(
                  tr('تخطّي — كمّل من غير أسئلة'),
                  style: TextStyle(color: p.muted2, fontSize: 11.5),
                ),
              ),
            ),
          ],
          if (m.clarifySent)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('⏳ ${tr('الوكيل بيكمّل الشغل…')}',
                  style: TextStyle(color: p.brand, fontSize: 11)),
            ),
          if (m.clarifyDeclined)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(tr('تم التخطي'), style: TextStyle(color: p.muted2, fontSize: 11)),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildQuestion(
    Palette p,
    AppState s,
    Msg m,
    Map<String, dynamic> q,
    String fallbackId,
    bool done,
  ) {
    final String qid = (q['id'] ?? fallbackId) as String;
    final String inputType = (q['inputType'] ?? 'choice') as String;
    final List<dynamic>? choices = q['choices'] as List<dynamic>?;
    final Map<String, dynamic>? saved =
        m.clarifyAnswers[qid] is Map<String, dynamic> ? m.clarifyAnswers[qid] as Map<String, dynamic> : null;

    if (inputType == 'text' || choices == null || choices.isEmpty) {
      final TextEditingController c = _controllerFor(qid, (saved?['text'] ?? '') as String);
      return <Widget>[
        AppField(
          controller: c,
          hint: tr('اكتب إجابتك…'),
          maxLines: 4,
          minLines: 1,
          fontSize: 12,
          readOnly: done,
          onChanged: (String v) => s.setClarifyAnswer(m, qid, null, v.trim()),
        ),
      ];
    }

    final bool multi = inputType == 'multi' || inputType == 'multi-choice' || inputType == 'checkbox';
    final List<String> selected =
        multi ? s.getClarifyMulti(m, qid) : <String>[(saved?['choiceId'] ?? '') as String];
    final List<Widget> out = <Widget>[];
    for (final dynamic raw in choices) {
      final String choice = raw.toString();
      if (choice.isEmpty) continue;
      final bool on = selected.contains(choice);
      out.add(Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: on ? p.brand.withValues(alpha: 0.14) : p.surface2,
          borderRadius: BorderRadius.circular(11),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: done
                ? null
                : () {
                    if (multi) {
                      final List<String> cur = s.getClarifyMulti(m, qid);
                      if (cur.contains(choice)) {
                        cur.remove(choice);
                      } else {
                        cur.add(choice);
                      }
                      s.setClarifyMulti(m, qid, cur);
                      s.notifyListeners();
                    } else {
                      s.setClarifyAnswer(m, qid, choice, null);
                      final String? err = s.maybeSendClarify(m);
                      if (err != null) s.toast(err);
                      s.notifyListeners();
                    }
                  },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: on ? p.brand.withValues(alpha: 0.7) : p.line),
              ),
              child: Text(
                choice,
                style: TextStyle(
                  color: on ? p.brand : p.text,
                  fontSize: 12,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ));
    }
    if (multi) {
      out.add(Padding(
        padding: const EdgeInsets.only(top: 2),
        child: BrandButton(
          label: tr('تأكيد الاختيارات'),
          height: 40,
          onTap: done
              ? null
              : () {
                  final String? err = s.maybeSendClarify(m);
                  if (err != null) s.toast(err);
                  s.notifyListeners();
                },
        ),
      ));
    }
    return out;
  }
}
