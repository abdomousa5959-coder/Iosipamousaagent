import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mode_agent/app_state.dart';
import 'package:mode_agent/i18n/tr.dart';
import 'package:mode_agent/models.dart';
import 'package:mode_agent/store/chat_store.dart';
import 'package:mode_agent/store/memory_store.dart';
import 'package:mode_agent/theme.dart';
import 'package:mode_agent/ui/shell.dart';
import 'package:mode_agent/ui/widgets.dart';

/// Loads the bundled Cairo faces so goldens show real Arabic shaping instead of
/// the test font's boxes.
Future<void> loadFonts() async {
  final TestWidgetsFlutterBinding binding = TestWidgetsFlutterBinding.ensureInitialized();
  binding.platformDispatcher.views.first.physicalSize = const Size(1170, 2532);
  binding.platformDispatcher.views.first.devicePixelRatio = 3.0;
  for (final int weight in <int>[400, 600, 700]) {
    final FontLoader loader = FontLoader('Cairo');
    loader.addFont(rootBundle.load('assets/fonts/Cairo-$weight.ttf'));
    await loader.load();
  }
}

/// Builds an AppState whose plugins are stubbed and whose cache is in memory,
/// so screens can be rendered without a phone.
Future<AppState> makeState({
  String theme = 'midnight',
  String lang = 'ar',
  Map<String, Object> extraPrefs = const <String, Object>{},
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'theme': theme,
    'lang': lang,
    ...extraPrefs,
  });
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (MethodCall call) async => Directory.systemTemp.path,
  );
  final AppState state = AppState(store: MemoryChatStore());
  await state.boot();
  return state;
}

Widget wrap(AppState state, Palette palette) {
  return ListenableBuilder(
    listenable: state,
    builder: (BuildContext context, Widget? _) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(palette),
      home: Pal(
        p: palette,
        child: Directionality(
          textDirection: isRtlLang(currentLang()) ? TextDirection.rtl : TextDirection.ltr,
          child: Shell(state: state),
        ),
      ),
    ),
  );
}

/// Fills the device cache the way a real session would have left it.
Future<void> fillDemoData(AppState s) async {
  final ChatStore store = s.store;
  final int now = DateTime.now().millisecondsSinceEpoch;

  await store.upsertConversations(<Conv>[
    Conv(
      id: 'c1',
      title: 'تطبيق آلة حاسبة بواجهة عربية',
      snippet: 'خلصت التطبيق — الـ APK جاهز في الملفات',
      created: now - 7200000,
      updated: now - 600000,
      pinned: true,
      msgCount: 12,
    ),
    Conv(
      id: 'c2',
      title: 'تحويل السكربت لتطبيق',
      snippet: 'محتاج أعرف اسم التطبيق الأول',
      created: now - 86400000,
      updated: now - 4000000,
      msgCount: 4,
    ),
    Conv(
      id: 'c3',
      title: '',
      snippet: '',
      created: now - 172800000,
      updated: now - 172800000,
    ),
  ]);

  // A file that was already downloaded, so the "saved on the device" state is
  // part of the screenshots.
  final File local = File('${Directory.systemTemp.path}/calculator-1.0.0.apk');
  await local.writeAsBytes(<int>[0x50, 0x4b, 0x03, 0x04, 0, 0, 0, 0]);
  await store.recordFile(StoredFile(
    cid: 'c1',
    name: 'calculator-1.0.0.apk',
    aid: 'a1',
    size: 8 * 1024 * 1024,
    savedAt: now,
    localPath: local.path,
  ));
  await store.recordFile(StoredFile(
    cid: 'c1',
    name: 'calculator-src.zip',
    aid: 'a2',
    size: 512000,
    savedAt: now - 1000,
  ));

  await store.replaceMessages('c1', <Msg>[
    Msg(t: MsgType.user, text: 'اعمل لي تطبيق آلة حاسبة بواجهة عربية', ts: now - 600000),
    Msg(
      t: MsgType.reason,
      text: 'المستخدم عايز آلة حاسبة بسيطة بواجهة عربية، هبنيها وأطلع APK.',
      ts: now - 590000,
    ),
    Msg(
      t: MsgType.tool,
      toolName: 'write_file',
      state: 'تم',
      text: '\$ lib/main.dart\nimport "package:flutter/material.dart";\n...',
      ts: now - 580000,
    ),
    Msg(
      t: MsgType.ai,
      text: 'تمام، بنيت التطبيق وجربته. الواجهة عربية بالكامل والاتجاه من اليمين للشمال، '
          'وفيه نسخة APK جاهزة للتحميل تحت.',
      ts: now - 570000,
    ),
    Msg(
      t: MsgType.file,
      fileAid: 'a1',
      fileCid: 'c1',
      fileName: 'calculator-1.0.0.apk',
      fileSize: 8 * 1024 * 1024,
      ts: now - 560000,
    ),
    Msg(
      t: MsgType.user,
      text: 'ابعتلي السورس كمان',
      ts: now - 555000,
      status: MsgStatus.failed,
    ),
    Msg(
      t: MsgType.clarify,
      clarifyReqId: 'req-1',
      clarifyQs: <String, dynamic>{
        'requestId': 'req-1',
        'questions': <dynamic>[
          <String, dynamic>{
            'id': 'q1',
            'prompt': 'تحب الواجهة تكون فاتحة ولا غامقة؟',
            'inputType': 'choice',
            'choices': <dynamic>['غامقة', 'فاتحة', 'زي إعدادات الجهاز'],
          },
          <String, dynamic>{
            'id': 'q2',
            'prompt': 'اكتب اسم التطبيق اللي يظهر على الشاشة',
            'inputType': 'text',
          },
        ],
      },
      ts: now - 540000,
    ),
  ]);

  await s.loadCache();
  s.currentConv = s.convs.first;
  s.view = 'chat';
  s.msgs = await store.loadMessages('c1');
  s.deviceId = 'dk_9f3a1c7e5b2d4a6c8e0f1a2b';
}

void main() {
  setUpAll(() async {
    await loadFonts();
  });

  testWidgets('gate screen renders in Arabic RTL', timeout: const Timeout(Duration(minutes: 3)),
      (WidgetTester tester) async {
    final AppState s = (await tester.runAsync(makeState))!;
    s.showGate('');
    await tester.pumpWidget(wrap(s, kMidnight));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('اكتب الباسورد بتاعك'), findsOneWidget);
    expect(find.text('دخول بالباسورد'), findsOneWidget);
    // The app name is user-visible here too.
    expect(find.text(AppState.appName), findsOneWidget);
    await expectLater(
      find.byType(Shell),
      matchesGoldenFile('goldens/gate_midnight_ar.png'),
    );
  });

  testWidgets('home screen lists conversations from the local cache',
      (WidgetTester tester) async {
    final AppState s = (await tester.runAsync(makeState))!;
    await tester.runAsync(() => fillDemoData(s));
    s.showHome();
    await tester.pumpWidget(wrap(s, kMidnight));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('تطبيق آلة حاسبة بواجهة عربية'), findsOneWidget);
    expect(find.text(AppState.appName), findsOneWidget);
    await expectLater(
      find.byType(Shell),
      matchesGoldenFile('goldens/home_midnight_ar.png'),
    );
  });

  testWidgets('chat screen renders every message kind', (WidgetTester tester) async {
    final AppState s = (await tester.runAsync(makeState))!;
    await tester.runAsync(() => fillDemoData(s));
    await tester.pumpWidget(wrap(s, kMidnight));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('▶ إرسال الإجابات'), findsOneWidget);
    // A message that never reached the server offers a retry.
    expect(find.text('لم يتم الإرسال — إعادة المحاولة'), findsOneWidget);
    await expectLater(
      find.byType(Shell),
      matchesGoldenFile('goldens/chat_midnight_ar.png'),
    );
  });

  testWidgets('offline banner replaces the empty state', (WidgetTester tester) async {
    final AppState s = (await tester.runAsync(makeState))!;
    await tester.runAsync(() => fillDemoData(s));
    s.offline = true;
    s.showHome();
    await tester.pumpWidget(wrap(s, kMidnight));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('مفيش نت — بتشوف النسخة المحفوظة على الجهاز'), findsOneWidget);
    expect(find.text('تطبيق آلة حاسبة بواجهة عربية'), findsOneWidget);
    await expectLater(
      find.byType(Shell),
      matchesGoldenFile('goldens/home_offline_ar.png'),
    );
  });

  testWidgets('files and settings screens render', (WidgetTester tester) async {
    final AppState s = (await tester.runAsync(makeState))!;
    await tester.runAsync(() => fillDemoData(s));
    s.showFiles();
    await tester.pumpWidget(wrap(s, kMidnight));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('calculator-1.0.0.apk'), findsOneWidget);
    expect(find.text('📦 2 ملف'), findsOneWidget);
    await expectLater(
      find.byType(Shell),
      matchesGoldenFile('goldens/files_midnight_ar.png'),
    );

    s.showSettings();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await expectLater(
      find.byType(Shell),
      matchesGoldenFile('goldens/settings_midnight_ar.png'),
    );
  });

  testWidgets('light theme in English is left to right', (WidgetTester tester) async {
    final AppState s = (await tester.runAsync(() => makeState(theme: 'light', lang: 'en')))!;
    await tester.runAsync(() => fillDemoData(s));
    s.showHome();
    await tester.pumpWidget(wrap(s, kLight));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(Directionality.of(tester.element(find.byType(Shell))), TextDirection.ltr);
    await expectLater(
      find.byType(Shell),
      matchesGoldenFile('goldens/home_light_en.png'),
    );
  });
}
