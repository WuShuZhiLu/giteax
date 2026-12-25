import 'package:flutter/material.dart';

@immutable
class GiteaxColors extends ThemeExtension<GiteaxColors> {
  const GiteaxColors({
    required this.bg,
    required this.panel,
    required this.inset,
    required this.border,
    required this.text,
    required this.muted,
    required this.faint,
    required this.accent,
    required this.green,
    required this.purple,
    required this.red,
    required this.yellow,
    required this.orange,
    required this.addBg,
    required this.delBg,
    required this.kw,
    required this.str,
    required this.com,
    required this.num,
    required this.typ,
  });

  final Color bg;
  final Color panel;
  final Color inset;
  final Color border;
  final Color text;
  final Color muted;
  final Color faint;
  final Color accent;
  final Color green;
  final Color purple;
  final Color red;
  final Color yellow;
  final Color orange;
  final Color addBg;
  final Color delBg;
  final Color kw;
  final Color str;
  final Color com;
  final Color num;
  final Color typ;

  static const dark = GiteaxColors(
    bg: Color(0xFF0D1117),
    panel: Color(0xFF161B22),
    inset: Color(0xFF0D1117),
    border: Color(0xFF30363D),
    text: Color(0xFFE6EDF3),
    muted: Color(0xFF8B949E),
    faint: Color(0xFF6E7681),
    accent: Color(0xFF2F81F7),
    green: Color(0xFF3FB950),
    purple: Color(0xFFA371F7),
    red: Color(0xFFF85149),
    yellow: Color(0xFFD29922),
    orange: Color(0xFFF78166),
    addBg: Color(0x2E2EA043),
    delBg: Color(0x29F85149),
    kw: Color(0xFFFF7B72),
    str: Color(0xFFA5D6FF),
    com: Color(0xFF8B949E),
    num: Color(0xFF79C0FF),
    typ: Color(0xFFFFA657),
  );

  static const light = GiteaxColors(
    bg: Color(0xFFFFFFFF),
    panel: Color(0xFFFFFFFF),
    inset: Color(0xFFF6F8FA),
    border: Color(0xFFD0D7DE),
    text: Color(0xFF1F2328),
    muted: Color(0xFF656D76),
    faint: Color(0xFF8C959F),
    accent: Color(0xFF0969DA),
    green: Color(0xFF1A7F37),
    purple: Color(0xFF8250DF),
    red: Color(0xFFCF222E),
    yellow: Color(0xFF9A6700),
    orange: Color(0xFFFD8C73),
    addBg: Color(0x2E2DA44E),
    delBg: Color(0x26CF222E),
    kw: Color(0xFFCF222E),
    str: Color(0xFF0A3069),
    com: Color(0xFF6E7781),
    num: Color(0xFF0550AE),
    typ: Color(0xFF953800),
  );

  @override
  GiteaxColors copyWith({
    Color? bg,
    Color? panel,
    Color? inset,
    Color? border,
    Color? text,
    Color? muted,
    Color? faint,
    Color? accent,
    Color? green,
    Color? purple,
    Color? red,
    Color? yellow,
    Color? orange,
    Color? addBg,
    Color? delBg,
    Color? kw,
    Color? str,
    Color? com,
    Color? num,
    Color? typ,
  }) {
    return GiteaxColors(
      bg: bg ?? this.bg,
      panel: panel ?? this.panel,
      inset: inset ?? this.inset,
      border: border ?? this.border,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      faint: faint ?? this.faint,
      accent: accent ?? this.accent,
      green: green ?? this.green,
      purple: purple ?? this.purple,
      red: red ?? this.red,
      yellow: yellow ?? this.yellow,
      orange: orange ?? this.orange,
      addBg: addBg ?? this.addBg,
      delBg: delBg ?? this.delBg,
      kw: kw ?? this.kw,
      str: str ?? this.str,
      com: com ?? this.com,
      num: num ?? this.num,
      typ: typ ?? this.typ,
    );
  }

  @override
  GiteaxColors lerp(ThemeExtension<GiteaxColors>? other, double t) {
    if (other is! GiteaxColors) return this;
    return GiteaxColors(
      bg: Color.lerp(bg, other.bg, t)!,
      panel: Color.lerp(panel, other.panel, t)!,
      inset: Color.lerp(inset, other.inset, t)!,
      border: Color.lerp(border, other.border, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      faint: Color.lerp(faint, other.faint, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      green: Color.lerp(green, other.green, t)!,
      purple: Color.lerp(purple, other.purple, t)!,
      red: Color.lerp(red, other.red, t)!,
      yellow: Color.lerp(yellow, other.yellow, t)!,
      orange: Color.lerp(orange, other.orange, t)!,
      addBg: Color.lerp(addBg, other.addBg, t)!,
      delBg: Color.lerp(delBg, other.delBg, t)!,
      kw: Color.lerp(kw, other.kw, t)!,
      str: Color.lerp(str, other.str, t)!,
      com: Color.lerp(com, other.com, t)!,
      num: Color.lerp(num, other.num, t)!,
      typ: Color.lerp(typ, other.typ, t)!,
    );
  }
}

extension GiteaxX on BuildContext {
  GiteaxColors get gc => Theme.of(this).extension<GiteaxColors>()!;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

ThemeData buildGiteaxTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final c = dark ? GiteaxColors.dark : GiteaxColors.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: c.accent,
    brightness: brightness,
  ).copyWith(
    primary: c.accent,
    onPrimary: Colors.white,
    surface: c.bg,
    onSurface: c.text,
    error: c.red,
    outline: c.border,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    extensions: [c],
  );
  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      foregroundColor: c.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleSpacing: 0,
      titleTextStyle: TextStyle(
        color: c.text,
        fontSize: 17,
        fontWeight: FontWeight.w800,
      ),
    ),
    dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor:
          dark ? const Color(0xFF30363D) : const Color(0xFF1F2328),
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.accent,
      selectionColor: c.accent.withValues(alpha: 0.3),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.panel,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      showDragHandle: true,
    ),
    textTheme: base.textTheme.apply(bodyColor: c.text, displayColor: c.text),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.white : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.green : null,
      ),
    ),
  );
}
