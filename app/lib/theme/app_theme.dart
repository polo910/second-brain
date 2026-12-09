import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/prefs.dart';

import 'tokens.dart';

/// How long a theme change cross-fades colors (spec 6: ~400 ms).
const themeTransitionDuration = Duration(milliseconds: 400);

/// What the user picked: a fixed theme, or "follow the system"
/// (Powder in light mode, Dark in dark mode).
sealed class ThemeChoice {
  const ThemeChoice();
}

class FollowSystem extends ThemeChoice {
  const FollowSystem();

  @override
  bool operator ==(Object other) => other is FollowSystem;

  @override
  int get hashCode => 0;
}

class FixedTheme extends ThemeChoice {
  const FixedTheme(this.id);
  final AppThemeId id;

  @override
  bool operator ==(Object other) => other is FixedTheme && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Current theme choice. Default: Powder. Remembered on this phone
/// ("system" or the theme name); read in main, so the first frame already
/// has the saved theme.
class ThemeChoiceNotifier extends Notifier<ThemeChoice> {
  static const prefKey = 'theme';

  bool _changed = false;

  @override
  ThemeChoice build() {
    if (ref.read(prefsProvider) case final prefs?) {
      return parse(prefs.getString(prefKey));
    }
    unawaited(_load());
    return const FixedTheme(AppThemeId.powder);
  }

  Future<void> _load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(prefKey);
      if (saved != null && !_changed && ref.mounted) state = parse(saved);
    } on Object {
      // No storage (e.g. in tests): keep the default.
    }
  }

  void select(ThemeChoice choice) {
    _changed = true;
    state = choice;
    SharedPreferences.getInstance()
        .then((p) => p.setString(prefKey, encode(choice)))
        .ignore();
  }

  static String encode(ThemeChoice c) => switch (c) {
    FollowSystem() => 'system',
    FixedTheme(:final id) => id.name,
  };

  static ThemeChoice parse(String? s) {
    if (s == 'system') return const FollowSystem();
    final id = AppThemeId.values.where((t) => t.name == s).firstOrNull;
    return FixedTheme(id ?? AppThemeId.powder);
  }
}

final themeChoiceProvider = NotifierProvider<ThemeChoiceNotifier, ThemeChoice>(
  ThemeChoiceNotifier.new,
);

/// Tokens exposed through [ThemeData] so they animate with the theme.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors(this.tokens);
  final ThemeTokens tokens;

  static ThemeTokens of(BuildContext context) =>
      Theme.of(context).extension<AppColors>()!.tokens;

  @override
  AppColors copyWith({ThemeTokens? tokens}) => AppColors(tokens ?? this.tokens);

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    final a = tokens;
    final b = other.tokens;
    Color c(Color x, Color y) => Color.lerp(x, y, t)!;
    return AppColors(
      ThemeTokens(
        isDark: t < 0.5 ? a.isDark : b.isDark,
        darkness: a.darkness + (b.darkness - a.darkness) * t,
        bg: c(a.bg, b.bg),
        surface: c(a.surface, b.surface),
        text: c(a.text, b.text),
        textMuted: c(a.textMuted, b.textMuted),
        accent: c(a.accent, b.accent),
        onAccent: c(a.onAccent, b.onAccent),
        accentStrong: c(a.accentStrong, b.accentStrong),
        tints: {for (final k in TileTint.values) k: c(a.tint(k), b.tint(k))},
        positive: c(a.positive, b.positive),
        gentle: c(a.gentle, b.gentle),
      ),
    );
  }
}

const appFontFamily = 'Nunito';

/// Typography (spec 5.1): tile title 17, status 15, small 13.
/// Headings 600–700, body 400–500.
TextTheme appTextTheme(ThemeTokens t) => TextTheme(
  headlineSmall: TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    color: t.text,
  ),
  titleMedium: TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: t.text,
  ),
  bodyMedium: TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: t.text,
  ),
  bodySmall: TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: t.textMuted,
  ),
  labelLarge: TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: t.text,
  ),
);

/// Color of a snack bar action ("Cofnij") on the inverse bar.
Color snackActionColor(ThemeTokens t) =>
    contrastRatio(t.accent, t.text) >= 4.5 ? t.accent : t.surface;

ThemeData buildTheme(ThemeTokens t) {
  final scheme = ColorScheme(
    brightness: t.isDark ? Brightness.dark : Brightness.light,
    primary: t.accent,
    onPrimary: t.onAccent,
    secondary: t.accentStrong,
    onSecondary: t.surface,
    error: t.gentle,
    onError: t.onAccent,
    surface: t.surface,
    onSurface: t.text,
  );
  final strong = t.accentStrong;
  // Disabled buttons keep Material's faded default.
  final enabledStrong = WidgetStateProperty.resolveWith<Color?>(
    (s) => s.contains(WidgetState.disabled) ? null : strong,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: t.bg,
    // Keyboard / switch access focus is marked with accentStrong (spec 6),
    // not Material's grey overlay.
    focusColor: t.accentStrong.withValues(alpha: 0.24),
    fontFamily: appFontFamily,
    textTheme: appTextTheme(t),
    // AppBars set their own bar style; keep it the same as the app's.
    appBarTheme: AppBarTheme(systemOverlayStyle: systemBarsStyle(t)),
    // The soft accent is too light for text and controls on the light
    // themes (2.4:1 on white); buttons and radios use the strong one.
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(foregroundColor: enabledStrong),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(foregroundColor: enabledStrong),
    ),
    // Selected segment: an accent fill with onAccent text (spec 6);
    // Material's default was surface-colored text on accentStrong.
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? t.accent : null,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? null
              : s.contains(WidgetState.selected)
              ? t.onAccent
              : t.text,
        ),
      ),
    ),
    // Inverse bar (text color behind surface-colored text). Material's
    // default action color was dark on the dark bar (D2); the accent is
    // used where it reaches 4.5:1, otherwise the content color.
    snackBarTheme: SnackBarThemeData(
      backgroundColor: t.text,
      contentTextStyle: TextStyle(
        color: t.surface,
        fontFamily: appFontFamily,
        fontSize: 15,
      ),
      actionTextColor: snackActionColor(t),
    ),
    // No red (spec 6): `gentle` marks an error border, but it is a fill
    // color too light for text, so the error message itself is in `text`.
    inputDecorationTheme: InputDecorationTheme(
      errorStyle: TextStyle(color: t.text, fontFamily: appFontFamily),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? strong : t.textMuted,
      ),
    ),
    extensions: [AppColors(t)],
  );
}

/// Theme settings for [MaterialApp]. "Follow system" uses themeMode.system,
/// so MaterialApp switches Powder ↔ Dark with the same animation.
({ThemeData theme, ThemeData darkTheme, ThemeMode mode}) themesFor(
  ThemeChoice choice,
) {
  return switch (choice) {
    FollowSystem() => (
      theme: buildTheme(themeTokens[AppThemeId.powder]!),
      darkTheme: buildTheme(themeTokens[AppThemeId.dark]!),
      mode: ThemeMode.system,
    ),
    FixedTheme(:final id) => (
      theme: buildTheme(themeTokens[id]!),
      darkTheme: buildTheme(themeTokens[id]!),
      mode: ThemeMode.light,
    ),
  };
}

/// Status and navigation bar style for a theme: transparent bars (edge to
/// edge) with icons that contrast with the theme background — dark icons on
/// the four light themes, light icons on Dark.
SystemUiOverlayStyle systemBarsStyle(ThemeTokens t) {
  final icons = t.isDark ? Brightness.light : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: const Color(0x00000000),
    statusBarIconBrightness: icons, // Android
    statusBarBrightness: t.isDark ? Brightness.dark : Brightness.light, // iOS
    systemNavigationBarColor: const Color(0x00000000),
    systemNavigationBarDividerColor: const Color(0x00000000),
    systemNavigationBarIconBrightness: icons,
    systemNavigationBarContrastEnforced: false,
    systemStatusBarContrastEnforced: false,
  );
}

/// Color the system draws bar icons in for [style] (for contrast tests).
Color systemBarIconColor(Brightness iconBrightness) =>
    iconBrightness == Brightness.dark
    ? const Color(0xFF000000)
    : const Color(0xFFFFFFFF);
