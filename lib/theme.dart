import 'package:material_ui/material_ui.dart';

/// One colour set. The names follow the original app's theme attributes so the
/// look matches screen for screen.
class Palette {
  const Palette({
    required this.name,
    required this.bg,
    required this.bg2,
    required this.surface,
    required this.surface2,
    required this.surface3,
    required this.line,
    required this.line2,
    required this.text,
    required this.text2,
    required this.muted,
    required this.muted2,
    required this.brand,
    required this.onBrand,
    required this.bubbleUser,
    required this.bubbleUserLine,
    required this.bubbleAi,
    required this.isLight,
  });

  final String name;
  final Color bg;
  final Color bg2;
  final Color surface;
  final Color surface2;
  final Color surface3;
  final Color line;
  final Color line2;
  final Color text;
  final Color text2;
  final Color muted;
  final Color muted2;
  final Color brand;
  final Color onBrand;
  final Color bubbleUser;
  final Color bubbleUserLine;
  final Color bubbleAi;
  final bool isLight;
}

const Color kDanger = Color(0xFFEF4444);
const Color kAmber = Color(0xFFF59E0B);
const Color kErrorText = Color(0xFFFFB3B3);

const Palette kMidnight = Palette(
  name: 'midnight',
  bg: Color(0xFF080B10),
  bg2: Color(0xFF0C1118),
  surface: Color(0xFF121A24),
  surface2: Color(0xFF172230),
  surface3: Color(0xFF1D2A3A),
  line: Color(0xFF22303F),
  line2: Color(0xFF2C3D50),
  text: Color(0xFFE9F0F9),
  text2: Color(0xFF8698AE),
  muted: Color(0xFF8698AE),
  muted2: Color(0xFF63758B),
  brand: Color(0xFF10B981),
  onBrand: Color(0xFF04120C),
  bubbleUser: Color(0xFF1A3A32),
  bubbleUserLine: Color(0xFF2E6B57),
  bubbleAi: Color(0xFF121A24),
  isLight: false,
);

const Palette kLight = Palette(
  name: 'light',
  bg: Color(0xFFF4F7FB),
  bg2: Color(0xFFFFFFFF),
  surface: Color(0xFFFFFFFF),
  surface2: Color(0xFFF1F5FA),
  surface3: Color(0xFFE7EEF7),
  line: Color(0xFFE0E8F2),
  line2: Color(0xFFCDD9E8),
  text: Color(0xFF0D1726),
  text2: Color(0xFF5D7186),
  muted: Color(0xFF5D7186),
  muted2: Color(0xFF8496A9),
  brand: Color(0xFF10B981),
  onBrand: Color(0xFF04120C),
  bubbleUser: Color(0xFFDCF3E9),
  bubbleUserLine: Color(0xFF9FDCC4),
  bubbleAi: Color(0xFFFFFFFF),
  isLight: true,
);

const Palette kOcean = Palette(
  name: 'ocean',
  bg: Color(0xFF06101C),
  bg2: Color(0xFF0A1A2A),
  surface: Color(0xFF0E2236),
  surface2: Color(0xFF123049),
  surface3: Color(0xFF173B57),
  line: Color(0xFF1C3E5A),
  line2: Color(0xFF275271),
  text: Color(0xFFE6F2FF),
  text2: Color(0xFFBCD6EE),
  muted: Color(0xFF7FA0BE),
  muted2: Color(0xFF5C7C99),
  brand: Color(0xFF22D3EE),
  onBrand: Color(0xFF04202A),
  bubbleUser: Color(0xFF10384F),
  bubbleUserLine: Color(0xFF1D5C7E),
  bubbleAi: Color(0xFF0E2236),
  isLight: false,
);

const Palette kForest = Palette(
  name: 'forest',
  bg: Color(0xFF07120C),
  bg2: Color(0xFF0B1A12),
  surface: Color(0xFF0F2419),
  surface2: Color(0xFF143020),
  surface3: Color(0xFF1A3C29),
  line: Color(0xFF1E4631),
  line2: Color(0xFF2A5C41),
  text: Color(0xFFE8F6EC),
  text2: Color(0xFFBFE3CB),
  muted: Color(0xFF86A996),
  muted2: Color(0xFF5F7F6E),
  brand: Color(0xFF4ADE80),
  onBrand: Color(0xFF04160A),
  bubbleUser: Color(0xFF12321F),
  bubbleUserLine: Color(0xFF2A5C41),
  bubbleAi: Color(0xFF0F2419),
  isLight: false,
);

const Palette kSunset = Palette(
  name: 'sunset',
  bg: Color(0xFF140A06),
  bg2: Color(0xFF1C0F0A),
  surface: Color(0xFF241410),
  surface2: Color(0xFF2E1A14),
  surface3: Color(0xFF3A221A),
  line: Color(0xFF45291F),
  line2: Color(0xFF57362A),
  text: Color(0xFFFBEDE6),
  text2: Color(0xFFE8C9B8),
  muted: Color(0xFFB08A76),
  muted2: Color(0xFF856757),
  brand: Color(0xFFFB923C),
  onBrand: Color(0xFF1A0A03),
  bubbleUser: Color(0xFF3A1F14),
  bubbleUserLine: Color(0xFF57362A),
  bubbleAi: Color(0xFF241410),
  isLight: false,
);

const Palette kViolet = Palette(
  name: 'violet',
  bg: Color(0xFF0A0714),
  bg2: Color(0xFF120C1E),
  surface: Color(0xFF180F2A),
  surface2: Color(0xFF1F1436),
  surface3: Color(0xFF281A45),
  line: Color(0xFF322457),
  line2: Color(0xFF412F6D),
  text: Color(0xFFF1EBFF),
  text2: Color(0xFFD3C6F0),
  muted: Color(0xFF9C8AC4),
  muted2: Color(0xFF756399),
  brand: Color(0xFFA78BFA),
  onBrand: Color(0xFF10052A),
  bubbleUser: Color(0xFF241640),
  bubbleUserLine: Color(0xFF412F6D),
  bubbleAi: Color(0xFF180F2A),
  isLight: false,
);

const Map<String, Palette> kPalettes = <String, Palette>{
  'midnight': kMidnight,
  'light': kLight,
  'ocean': kOcean,
  'forest': kForest,
  'sunset': kSunset,
  'violet': kViolet,
};

const List<String> kThemeCodes = <String>[
  'auto',
  'midnight',
  'ocean',
  'forest',
  'sunset',
  'violet',
  'light',
];

const List<String> kThemeNames = <String>[
  '🎨 تلقائي (نهار/ليل)',
  '🌙 Midnight',
  '🌊 Ocean',
  '🌲 Forest',
  '🌇 Sunset',
  '🔮 Violet',
  '☀️ Light',
];

/// Resolve the saved theme name to a palette. `auto` follows the clock:
/// light between 07:00 and 19:00, midnight otherwise.
Palette paletteFor(String theme, {DateTime? now, Brightness? platformBrightness}) {
  String t = theme;
  if (t == 'auto') {
    final DateTime n = now ?? DateTime.now();
    bool day = n.hour >= 7 && n.hour < 19;
    if (platformBrightness == Brightness.light) day = true;
    if (platformBrightness == Brightness.dark) day = false;
    t = day ? 'light' : 'midnight';
  }
  return kPalettes[t] ?? kMidnight;
}

ThemeData buildTheme(Palette p) {
  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: p.brand,
    brightness: p.isLight ? Brightness.light : Brightness.dark,
  ).copyWith(
    surface: p.surface,
    primary: p.brand,
    onPrimary: p.onBrand,
    error: kDanger,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.bg,
    fontFamily: 'Cairo',
    splashFactory: InkSparkle.splashFactory,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.brand,
      selectionColor: p.brand.withValues(alpha: 0.32),
      selectionHandleColor: p.brand,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: TextStyle(
        color: p.text,
        fontSize: 16,
        fontWeight: FontWeight.w700,
        fontFamily: 'Cairo',
      ),
      contentTextStyle: TextStyle(color: p.text2, fontSize: 13, fontFamily: 'Cairo'),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.surface3,
      contentTextStyle: TextStyle(color: p.text, fontFamily: 'Cairo', fontSize: 13),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.brand),
    dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
    listTileTheme: ListTileThemeData(textColor: p.text, iconColor: p.text2),
  );
}
