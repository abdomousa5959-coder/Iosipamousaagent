import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../i18n/tr.dart';
import '../prefs.dart';
import '../theme.dart';
import 'dialogs.dart';
import 'widgets.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.state});

  final AppState state;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _server;
  late final TextEditingController _pass;

  @override
  void initState() {
    super.initState();
    _server = TextEditingController(text: widget.state.api.server);
    _pass = TextEditingController(text: widget.state.api.password);
  }

  @override
  void dispose() {
    _server.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final AppState s = widget.state;
    await s.setServer(_server.text);
    final String pw = _pass.text.trim();
    if (pw.isNotEmpty && pw != s.api.password) {
      await s.login(pw);
    } else {
      s.toast('اتحفظ ✅');
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState s = widget.state;
    final Palette p = Pal.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.brand.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                      border: Border.all(color: p.brand.withValues(alpha: 0.4)),
                    ),
                    alignment: Alignment.center,
                    child: const Text('🤖', style: TextStyle(fontSize: 18)),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          s.accountEmail.isEmpty ? tr('حساب تلقائي') : s.accountEmail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.text, fontSize: 13.5, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.isLoggedIn ? tr('متصل بالسيرفر ✓') : tr('مش مسجل دخول'),
                          style: TextStyle(
                            color: s.isLoggedIn ? p.brand : p.muted2,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SelectableText(
                '${tr('بصمة الجهاز')}: ${s.deviceId}',
                style: TextStyle(color: p.muted2, fontSize: 10),
              ),
              const SizedBox(height: 4),
              Text(
                'Mode Agent ${s.version} · Flutter',
                style: TextStyle(color: p.muted2, fontSize: 10),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppField(
          controller: _server,
          hint: 'http://…',
          keyboard: TextInputType.url,
          fontSize: 13,
          prefixIcon: Icon(Icons.dns_outlined, size: 18, color: p.muted2),
        ),
        const SizedBox(height: 9),
        AppField(
          controller: _pass,
          hint: tr('الباسورد'),
          obscure: true,
          fontSize: 13,
          prefixIcon: Icon(Icons.lock_outline, size: 18, color: p.muted2),
        ),
        const SizedBox(height: 9),
        BrandButton(label: tr('حفظ'), height: 46, onTap: _save),
        const SizedBox(height: 18),
        GroupCard(
          title: tr('المحادثات'),
          children: <Widget>[
            SettingRow(
              icon: '☁️',
              label: tr('مزامنة المحادثات'),
              desc: tr('جيب كل محادثاتك من السيرفر'),
              onTap: () {
                s.toast('بنزامن…');
                s.syncConversations(true);
              },
            ),
            SettingRow(
              icon: '♻️',
              label: tr('استرجاع المحادثات المحذوفة'),
              desc: tr('اللي حذفته ولسه على السيرفر'),
              onTap: s.restoreDeleted,
            ),
            SettingRow(
              icon: '📱',
              label: tr('استعادة تلقائية من الجهاز'),
              desc: tr('بترجّع الحساب والباسورد'),
              onTap: () async {
                final bool ok = (await s.restoreDevice()).ok;
                if (ok) s.toast('✅ تم');
              },
            ),
            SettingRow(
              icon: '🔄',
              label: tr('استعادة بالباسورد'),
              desc: tr('لو الجهاز اتغير'),
              onTap: () async {
                final String pw = _pass.text.trim();
                if (pw.isEmpty) {
                  s.toast('اكتب الباسورد فوق الأول');
                  return;
                }
                await s.restoreEmail(pw);
              },
            ),
            SettingRow(
              icon: '🚪',
              label: tr('تسجيل خروج'),
              desc: tr('هيتمسح من الجهاز (السيرفر لسه فيه)'),
              danger: true,
              onTap: () async {
                final bool? ok = await showDialog<bool>(
                  context: context,
                  builder: (BuildContext ctx) => AlertDialog(
                    title: Text(tr('تسجيل خروج؟')),
                    actions: <Widget>[
                      TextButton(
                          onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('إلغاء'))),
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: Text(tr('تسجيل خروج'), style: const TextStyle(color: kDanger)),
                      ),
                    ],
                  ),
                );
                if (ok == true) await s.logout();
              },
            ),
          ],
        ),
        const SizedBox(height: 16),
        GroupCard(
          title: tr('المظهر'),
          children: <Widget>[
            SettingRow(
              icon: '🎨',
              label: tr('الثيم'),
              value: _themeLabel(s),
              onTap: () => showThemePicker(context, s),
            ),
            SettingRow(
              icon: '💡',
              label: tr('إبقاء الشاشة مفتوحة'),
              value: s.prefs.flag(Prefs.kAwake) ? tr('مفعّل') : tr('مقفول'),
              onTap: () {
                final bool on = !s.prefs.flag(Prefs.kAwake);
                s.prefs.setFlag(Prefs.kAwake, on);
                s.notifyListeners();
              },
            ),
            SettingRow(
              icon: '🌍',
              label: tr('لغة التطبيق'),
              value: kLangNames[kLangCodes.contains(s.lang) ? kLangCodes.indexOf(s.lang) : 0],
              onTap: () => showLanguagePicker(context, s),
            ),
            SettingRow(
              icon: '⬇',
              label: tr('النزول التلقائي لآخر رسالة'),
              value: s.prefs.flag(Prefs.kAutoscroll) ? tr('مفعّل') : tr('مقفول'),
              onTap: () {
                s.prefs.setFlag(Prefs.kAutoscroll, !s.prefs.flag(Prefs.kAutoscroll));
                s.notifyListeners();
              },
            ),
            SettingRow(
              icon: '🔔',
              label: tr('إشعار عند نهاية الرد'),
              value: s.prefs.flag(Prefs.kNotify, true) ? tr('مفعّل') : tr('مقفول'),
              onTap: () {
                final bool on = !s.prefs.flag(Prefs.kNotify, true);
                s.prefs.setFlag(Prefs.kNotify, on);
                s.notifyListeners();
              },
            ),
          ],
        ),
        const SizedBox(height: 16),
        GroupCard(
          title: tr('أدوات وتشخيص'),
          children: <Widget>[
            SettingRow(
              icon: '🐞',
              label: tr('سجل الأخطاء'),
              desc: tr('اعرض آخر 40 خطأ لو حصل مشكلة'),
              onTap: () => showErrorLog(context, s),
            ),
            SettingRow(
              icon: '📋',
              label: tr('نسخ بصمة الجهاز'),
              onTap: () => s.copyText(s.deviceId),
            ),
            SettingRow(
              icon: 'ℹ️',
              label: tr('عن التطبيق'),
              value: 'Mode Agent ${s.version}',
              onTap: () => showAbout(context, s),
            ),
          ],
        ),
      ],
    );
  }

  String _themeLabel(AppState s) {
    final String name = s.theme == 'auto' ? paletteFor('auto', platformBrightness: Theme.of(context).brightness).name : s.theme;
    switch (name) {
      case 'light':
        return tr('فاتح');
      case 'ocean':
        return 'Ocean';
      case 'forest':
        return 'Forest';
      case 'sunset':
        return 'Sunset';
      case 'violet':
        return 'Violet';
      default:
        return 'Midnight';
    }
  }
}
