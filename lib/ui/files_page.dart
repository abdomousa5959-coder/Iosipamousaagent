import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../i18n/tr.dart';
import '../models.dart';
import '../store/chat_store.dart';
import '../theme.dart';
import 'dialogs.dart';
import 'widgets.dart';

class FilesPage extends StatelessWidget {
  const FilesPage({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final AppState s = state;
    final Palette p = Pal.of(context);
    final List<StoredFile> rows = s.allFiles;

    if (rows.isEmpty) {
      return EmptyHint(
        emoji: '📦',
        title: tr('مفيش ملفات لسه'),
        body: tr('أول ما الوكيل يبني تطبيق ويبعت APK\nأو أرشيف سورس، هتلاقيه هنا جاهز للتحميل.'),
      );
    }

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 6),
          child: Row(
            children: <Widget>[
              Pill(tr('📦 ${rows.length} ملف')),
              const SizedBox(width: 6),
              Pill(
                tr('${s.downloadedCount} محفوظ على الجهاز'),
                color: p.brand,
                background: p.brand.withValues(alpha: 0.12),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (BuildContext ctx, int i) {
              final StoredFile r = rows[i];
              final bool apk = r.name.toLowerCase().endsWith('.apk');
              final bool saved = r.localPath.isNotEmpty;
              return Container(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 11, 12, 11),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: saved ? p.brand.withValues(alpha: 0.35) : p.line),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: p.surface2,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: p.line2),
                      ),
                      alignment: Alignment.center,
                      child: Text(fileIcon(r.name), style: const TextStyle(fontSize: 18)),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            r.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: p.text, fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  clip(r.convTitle.isEmpty ? tr('محادثة') : r.convTitle, 24),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: p.muted2, fontSize: 10.5),
                                ),
                              ),
                              if (saved) ...<Widget>[
                                const SizedBox(width: 6),
                                Icon(Icons.offline_pin, size: 12, color: p.brand),
                                const SizedBox(width: 2),
                                Text(
                                  tr('محفوظ'),
                                  style: TextStyle(color: p.brand, fontSize: 10),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: saved ? p.brand.withValues(alpha: 0.16) : p.surface2,
                      borderRadius: BorderRadius.circular(10),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          if (saved) {
                            openLocalFile(context, s, r.localPath, r.name);
                          } else {
                            showDownloadDialog(
                              context,
                              s,
                              cid: r.cid,
                              aid: r.aid,
                              name: r.name,
                              installAfter: apk,
                            );
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: saved ? p.brand.withValues(alpha: 0.5) : p.line),
                          ),
                          child: Text(
                            saved ? (apk ? tr('تثبيت') : tr('فتح')) : tr('تحميل'),
                            style: TextStyle(
                              color: saved ? p.brand : p.text2,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
