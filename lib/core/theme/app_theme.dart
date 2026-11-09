import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ilova mavzusi: tizim, yorug' yoki qorong'i rejim.
final ValueNotifier<ThemeMode> appThemeModeNotifier = ValueNotifier<ThemeMode>(ThemeMode.system);

const _themePrefKey = 'settings.theme_mode';

Future<void> initThemeMode() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_themePrefKey);
    if (saved == 'light') {
      appThemeModeNotifier.value = ThemeMode.light;
    } else if (saved == 'dark') {
      appThemeModeNotifier.value = ThemeMode.dark;
    } else {
      appThemeModeNotifier.value = ThemeMode.system;
    }
  } catch (_) {}
}

Future<void> updateThemeMode(ThemeMode mode) async {
  appThemeModeNotifier.value = mode;
  try {
    final prefs = await SharedPreferences.getInstance();
    final str = mode == ThemeMode.light ? 'light' : (mode == ThemeMode.dark ? 'dark' : 'system');
    await prefs.setString(_themePrefKey, str);
  } catch (_) {}
}

/// Dizayn ranglari (AvtoHisob dizayni: ko‘zga qulay ko‘k palitra).
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.card,
    required this.ink,
    required this.muted,
    required this.icon,
    required this.line,
    required this.field,
    required this.divider,
    required this.track,
    required this.photo,
    required this.accent,
    required this.onAccent,
    required this.accentBg,
    required this.okBg,
    required this.okInk,
    required this.warnBg,
    required this.warnInk,
    required this.badBg,
    required this.badInk,
    required this.bad,
    required this.badge,
    required this.hero,
    required this.onHero,
    required this.heroMuted,
    required this.heroUp,
  });

  final Color bg;
  final Color card;
  final Color ink;
  final Color muted;
  final Color icon;
  final Color line;
  final Color field;
  final Color divider;
  final Color track;
  final Color photo;
  final Color accent;
  final Color onAccent;

  /// Ko'k (brend) belgi orqasidagi och fon: tanlangan element, belgi plitkasi.
  final Color accentBg;
  final Color okBg;
  final Color okInk;
  final Color warnBg;
  final Color warnInk;
  final Color badBg;
  final Color badInk;
  final Color bad;
  final Color badge;
  final Color hero;
  final Color onHero;
  final Color heroMuted;
  final Color heroUp;

  // Convenience & backward-compatible aliases
  Color get ok => okInk;
  Color get okContainer => okBg;
  Color get warn => warnInk;
  Color get warnContainer => warnBg;
  Color get badContainer => badBg;
  Color get mutedContainer => track;

  static const light = AppColors(
    bg: Color(0xFFF3F5F8),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF1E2633),
    muted: Color(0xFF5A6474),
    icon: Color(0xFF5A6474),
    line: Color(0xFFE1E6ED),
    field: Color(0xFFC9D1DC),
    divider: Color(0xFFEEF1F5),
    track: Color(0xFFEDF0F4),
    photo: Color(0xFFEDF0F4),
    accent: Color(0xFF2F6BD3),
    onAccent: Color(0xFFFFFFFF),
    accentBg: Color(0xFFE8F0FC),
    okBg: Color(0xFFE8F5EE),
    okInk: Color(0xFF1F8A5B),
    warnBg: Color(0xFFFDF4E6),
    warnInk: Color(0xFFB0650B),
    badBg: Color(0xFFFCECEC),
    badInk: Color(0xFFD23C3C),
    bad: Color(0xFFD23C3C),
    badge: Color(0xFFE5484D),
    hero: Color(0xFF1F2D44),
    onHero: Color(0xFFFFFFFF),
    heroMuted: Color(0xFFA9B6C9),
    heroUp: Color(0xFF7FB0FF),
  );

  static const dark = AppColors(
    bg: Color(0xFF12171F),
    card: Color(0xFF1A212B),
    ink: Color(0xFFE6EBF2),
    muted: Color(0xFFA3ADBB),
    icon: Color(0xFFA3ADBB),
    line: Color(0xFF2C3542),
    field: Color(0xFF374252),
    divider: Color(0xFF222A35),
    track: Color(0xFF242D39),
    photo: Color(0xFF242D39),
    accent: Color(0xFF5B8FE6),
    onAccent: Color(0xFFFFFFFF),
    accentBg: Color(0xFF1D2C46),
    okBg: Color(0xFF173226),
    okInk: Color(0xFF4CC38A),
    warnBg: Color(0xFF35280F),
    warnInk: Color(0xFFE8B04F),
    badBg: Color(0xFF3A1C1E),
    badInk: Color(0xFFF07A7A),
    bad: Color(0xFFF07A7A),
    badge: Color(0xFFE5484D),
    hero: Color(0xFF1C2A40),
    onHero: Color(0xFFE6EBF2),
    heroMuted: Color(0xFFA5B4C8),
    heroUp: Color(0xFF8FB4F2),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      bg: l(bg, other.bg),
      card: l(card, other.card),
      ink: l(ink, other.ink),
      muted: l(muted, other.muted),
      icon: l(icon, other.icon),
      line: l(line, other.line),
      field: l(field, other.field),
      divider: l(divider, other.divider),
      track: l(track, other.track),
      photo: l(photo, other.photo),
      accent: l(accent, other.accent),
      onAccent: l(onAccent, other.onAccent),
      accentBg: l(accentBg, other.accentBg),
      okBg: l(okBg, other.okBg),
      okInk: l(okInk, other.okInk),
      warnBg: l(warnBg, other.warnBg),
      warnInk: l(warnInk, other.warnInk),
      badBg: l(badBg, other.badBg),
      badInk: l(badInk, other.badInk),
      bad: l(bad, other.bad),
      badge: l(badge, other.badge),
      hero: l(hero, other.hero),
      onHero: l(onHero, other.onHero),
      heroMuted: l(heroMuted, other.heroMuted),
      heroUp: l(heroUp, other.heroUp),
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

class AppTheme {
  const AppTheme._();

  /// Ilova ichiga qo'shilgan shrift (assets/fonts), internet kerak emas.
  static const fontFamily = 'Onest';

  // Tema bir marta quriladi va keshda turadi (ColorScheme.fromSeed og'ir hisob —
  // har almashtirishda qayta qurish tugma bosilganda qotishga sabab bo'lardi).
  static final ThemeData _light = _build(Brightness.light);
  static final ThemeData _dark = _build(Brightness.dark);

  static ThemeData light() => _light;

  static ThemeData dark() => _dark;

  static ThemeData _build(Brightness brightness) {
    final c = brightness == Brightness.light ? AppColors.light : AppColors.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: c.accent,
      brightness: brightness,
      primary: c.accent,
      onPrimary: c.onAccent,
      surface: c.bg,
      onSurface: c.ink,
      error: c.bad,
    );
    final base = ThemeData(useMaterial3: true, brightness: brightness, colorScheme: scheme, fontFamily: fontFamily);
    final textTheme = base.textTheme.apply(fontFamily: fontFamily, bodyColor: c.ink, displayColor: c.ink);
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c.field),
    );

    return base.copyWith(
      scaffoldBackgroundColor: c.bg,
      cardColor: c.card,
      cardTheme: CardThemeData(color: c.card, elevation: 0, surfaceTintColor: Colors.transparent),
      textTheme: textTheme,
      extensions: [c],
      appBarTheme: AppBarTheme(
        backgroundColor: c.bg,
        foregroundColor: c.ink,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.card,
        border: fieldBorder,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.bad),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        hintStyle: TextStyle(color: c.icon, fontSize: 15, fontWeight: FontWeight.w500),
        labelStyle: TextStyle(color: c.muted, fontSize: 15, fontWeight: FontWeight.w500),
        floatingLabelStyle: TextStyle(color: c.accent, fontSize: 13, fontWeight: FontWeight.w600),
      ),
      textSelectionTheme: TextSelectionThemeData(cursorColor: c.accent),
      // Sahifalar orasida yumshoq, qisqa o'tish.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder(), TargetPlatform.iOS: CupertinoPageTransitionsBuilder()},
      ),
      splashFactory: InkSparkle.splashFactory,
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      dialogTheme: DialogThemeData(backgroundColor: c.card, surfaceTintColor: Colors.transparent),
      popupMenuTheme: PopupMenuThemeData(color: c.card, surfaceTintColor: Colors.transparent),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: c.line),
        ),
        contentTextStyle: TextStyle(fontFamily: fontFamily, fontSize: 14, fontWeight: FontWeight.w600, color: c.ink),
        actionTextColor: c.accent,
      ),
      dividerTheme: DividerThemeData(color: c.divider, space: 1, thickness: 1),
      listTileTheme: ListTileThemeData(
        textColor: c.ink,
        iconColor: c.icon,
        titleTextStyle: TextStyle(fontFamily: fontFamily, fontSize: 15, fontWeight: FontWeight.w600, color: c.ink),
        subtitleTextStyle: TextStyle(fontFamily: fontFamily, fontSize: 13, color: c.muted),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return c.accent;
          }
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(c.onAccent),
        side: BorderSide(color: c.line, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
    );
  }
}
