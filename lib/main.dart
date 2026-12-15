import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'i18n/tr.dart';
import 'native.dart';
import 'prefs.dart';
import 'theme.dart';
import 'ui/shell.dart';
import 'ui/widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ModeAgentApp());
}

class ModeAgentApp extends StatefulWidget {
  const ModeAgentApp({super.key});

  @override
  State<ModeAgentApp> createState() => _ModeAgentAppState();
}

class _ModeAgentAppState extends State<ModeAgentApp> {
  final AppState _state = AppState();
  bool? _awakeApplied;

  @override
  void initState() {
    super.initState();
    _state.addListener(_applyAwake);
    _state.boot();
  }

  @override
  void dispose() {
    _state.removeListener(_applyAwake);
    _state.dispose();
    super.dispose();
  }

  void _applyAwake() {
    if (!_state.ready) return;
    final bool awake = _state.prefs.flag(Prefs.kAwake);
    if (awake == _awakeApplied) return;
    _awakeApplied = awake;
    Native.keepAwake(awake);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _state,
      builder: (BuildContext context, Widget? _) {
        if (!_state.ready) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            home: const Scaffold(body: Center(child: CircularProgressIndicator())),
          );
        }
        final Palette palette = paletteFor(
          _state.theme,
          platformBrightness: WidgetsBinding.instance.platformDispatcher.platformBrightness,
        );
        final String lang = currentLang();
        final Locale locale = Locale(lang);
        return MaterialApp(
          title: AppState.appName,
          debugShowCheckedModeBanner: false,
          theme: buildTheme(palette),
          locale: locale,
          supportedLocales: const <Locale>[
            Locale('ar'),
            Locale('en'),
            Locale('fr'),
            Locale('es'),
            Locale('de'),
            Locale('tr'),
            Locale('ru'),
            Locale('hi'),
            Locale('ur'),
            Locale('id'),
          ],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (BuildContext context, Widget? child) {
            return Pal(
              p: palette,
              child: Directionality(
                textDirection: isRtlLang(lang) ? TextDirection.rtl : TextDirection.ltr,
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
          home: Shell(state: _state),
        );
      },
    );
  }
}
