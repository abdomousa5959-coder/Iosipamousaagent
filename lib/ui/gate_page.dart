import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n/tr.dart';
import '../theme.dart';
import 'widgets.dart';

class GatePage extends StatefulWidget {
  const GatePage({super.key, required this.state});

  final AppState state;

  @override
  State<GatePage> createState() => _GatePageState();
}

class _GatePageState extends State<GatePage> {
  late final TextEditingController _pass;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _pass = TextEditingController(text: widget.state.api.password);
  }

  @override
  void dispose() {
    _pass.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _login() async {
    final String pw = _pass.text.trim();
    if (pw.length < 4) {
      widget.state.showGate(tr('الباسورد لازم يكون 4 حروف على الأقل'));
      return;
    }
    await _run(() async {
      final LoginResult r = await widget.state.login(pw);
      if (r.ok) _offerPasswordCopy();
    });
  }

  Future<void> _device() async {
    await _run(() async {
      final LoginResult r = await widget.state.restoreDevice();
      if (r.ok) _offerPasswordCopy();
    });
  }

  Future<void> _email() async {
    final String pw = _pass.text.trim();
    if (pw.isEmpty) {
      widget.state.showGate(tr('اكتب باسوردك الأول عشان نستعيد الحساب'));
      return;
    }
    await _run(() async {
      await widget.state.restoreEmail(pw);
    });
  }

  void _offerPasswordCopy() {
    final AppState s = widget.state;
    final String pw = s.api.password;
    if (pw.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr('✅ تم استعادة حسابك')),
        content: Text(
          '${tr('الحساب')}: ${s.accountEmail}\n\n${tr('الباسورد')}:\n$pw\n\n'
          '${tr('احفظه كويس — ده مفتاح حسابك.')}',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () {
              s.copyText(pw);
              Navigator.of(ctx).pop();
            },
            child: Text(tr('📋 انسخ')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(tr('تمام')),
          ),
        ],
      ),
    );
  }

  Future<void> _changeServer() async {
    final AppState s = widget.state;
    final TextEditingController c = TextEditingController(text: s.api.server);
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr('عنوان السيرفر')),
        content: AppField(controller: c, hint: 'http://…', keyboard: TextInputType.url),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr('إلغاء'))),
          TextButton(
            onPressed: () async {
              await s.setServer(c.text);
              if (ctx.mounted) Navigator.of(ctx).pop();
              s.toast('اتحفظ ✅');
            },
            child: Text(tr('حفظ')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState s = widget.state;
    final Palette p = Pal.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(26, 40, 26, 34),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[p.brand.withValues(alpha: 0.32), p.surface2],
              ),
              border: Border.all(color: p.brand.withValues(alpha: 0.45)),
            ),
            alignment: Alignment.center,
            child: const Text('🔐', style: TextStyle(fontSize: 42)),
          ),
          const SizedBox(height: 24),
          Text(
            tr('اكتب الباسورد بتاعك'),
            style: TextStyle(color: p.text, fontSize: 21, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 11),
          Text(
            tr('الباسورد هو حسابك. نفس الباسورد على أي جهاز\nأو شبكة أو VPN بيرجّع نفس الحساب وكل محادثاتك.\nنسيت باسوردك؟ دوس «استعادة تلقائية من الجهاز».'),
            textAlign: TextAlign.center,
            style: TextStyle(color: p.muted2, fontSize: 12.5, height: 1.6),
          ),
          if (s.gateError.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 18),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: kDanger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kDanger.withValues(alpha: 0.4)),
              ),
              child: Text(
                tr(s.gateError),
                style: const TextStyle(color: kErrorText, fontSize: 12, height: 1.5),
              ),
            ),
          const SizedBox(height: 18),
          AppField(
            controller: _pass,
            hint: tr('باسوردك (4 حروف على الأقل)'),
            obscure: true,
            fontSize: 16,
            onSubmitted: (_) => _login(),
          ),
          const SizedBox(height: 13),
          BrandButton(label: tr('دخول بالباسورد'), onTap: _busy ? null : _login, height: 52),
          const SizedBox(height: 9),
          GhostButton(label: tr('📱 استعادة تلقائية من الجهاز'), onTap: _busy ? null : _device),
          const SizedBox(height: 9),
          SizedBox(
            height: 44,
            width: double.infinity,
            child: TextButton(
              onPressed: _busy ? null : _email,
              child: Text(
                tr('استعادة بالباسورد (الإيميل)'),
                style: TextStyle(color: p.text2, fontSize: 12.5),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            tr('باسورد جديد؟ هيتعمل حساب جديد تلقائيًا.\nجهاز واحد = حساب واحد.'),
            textAlign: TextAlign.center,
            style: TextStyle(color: p.muted2, fontSize: 11, height: 1.6),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: _changeServer,
            child: Text(tr('تغيير السيرفر'), style: TextStyle(color: p.muted2, fontSize: 11)),
          ),
          if (_busy)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: p.brand),
              ),
            ),
        ],
      ),
    );
  }
}
