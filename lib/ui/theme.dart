import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Cached display styles — building GoogleFonts styles inside `build` methods
/// re-resolves the font on every frame, which shows up as scroll jank.
class TourneezText {
  /// Wordmark / hero numerals.
  static final display = GoogleFonts.fraunces(
    fontSize: 34,
    fontWeight: FontWeight.w700,
    height: 1.05,
    letterSpacing: -0.6,
  );

  static final brand = GoogleFonts.fraunces(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
  );

  static final heading = GoogleFonts.fraunces(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
  );

  static final section = GoogleFonts.fraunces(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
  );

  /// Small all-caps label that sits above a section or inside a card.
  static final eyebrow = GoogleFonts.dmSans(
    fontSize: 11,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.3,
  );

  /// Scores and table figures. Tabular digits stop columns jittering as
  /// results come in.
  static final score = GoogleFonts.dmSans(
    fontSize: 18,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.2,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  static final stat = GoogleFonts.dmSans(
    fontWeight: FontWeight.w600,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

/// Design tokens Material's [ThemeData] has no slot for.
///
/// Read with `TourneezTokens.of(context)`.
@immutable
class TourneezTokens extends ThemeExtension<TourneezTokens> {
  const TourneezTokens({
    required this.gold,
    required this.success,
    required this.warning,
    required this.heroGradient,
    required this.accentGradient,
    required this.cardShadow,
    required this.liftedShadow,
    required this.hairline,
    required this.tableHeader,
  });

  /// Champions, titles, first place.
  final Color gold;
  final Color success;
  final Color warning;

  /// Wash behind hero headers.
  final List<Color> heroGradient;

  /// Primary to secondary sweep for emphasis surfaces.
  final List<Color> accentGradient;

  final List<BoxShadow> cardShadow;
  final List<BoxShadow> liftedShadow;

  /// Divider colour for dense tables and card seams.
  final Color hairline;
  final Color tableHeader;

  static TourneezTokens of(BuildContext context) =>
      Theme.of(context).extension<TourneezTokens>()!;

  // Shape scale — kept here so every surface rounds consistently.
  static const radiusSm = 10.0;
  static const radiusMd = 14.0;
  static const radiusLg = 18.0;
  static const radiusXl = 24.0;
  static const radiusPill = 999.0;

  // Spacing scale.
  static const space1 = 4.0;
  static const space2 = 8.0;
  static const space3 = 12.0;
  static const space4 = 16.0;
  static const space5 = 20.0;
  static const space6 = 24.0;
  static const space8 = 32.0;

  // Motion.
  static const durationFast = Duration(milliseconds: 140);
  static const durationBase = Duration(milliseconds: 220);
  static const durationSlow = Duration(milliseconds: 380);
  static const curveStandard = Curves.easeOutCubic;
  static const curveEmphasized = Cubic(0.2, 0.0, 0.0, 1.0);

  @override
  TourneezTokens copyWith({
    Color? gold,
    Color? success,
    Color? warning,
    List<Color>? heroGradient,
    List<Color>? accentGradient,
    List<BoxShadow>? cardShadow,
    List<BoxShadow>? liftedShadow,
    Color? hairline,
    Color? tableHeader,
  }) {
    return TourneezTokens(
      gold: gold ?? this.gold,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      heroGradient: heroGradient ?? this.heroGradient,
      accentGradient: accentGradient ?? this.accentGradient,
      cardShadow: cardShadow ?? this.cardShadow,
      liftedShadow: liftedShadow ?? this.liftedShadow,
      hairline: hairline ?? this.hairline,
      tableHeader: tableHeader ?? this.tableHeader,
    );
  }

  @override
  TourneezTokens lerp(ThemeExtension<TourneezTokens>? other, double t) {
    if (other is! TourneezTokens) return this;
    return TourneezTokens(
      gold: Color.lerp(gold, other.gold, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      heroGradient: _lerpColors(heroGradient, other.heroGradient, t),
      accentGradient: _lerpColors(accentGradient, other.accentGradient, t),
      cardShadow: BoxShadow.lerpList(cardShadow, other.cardShadow, t)!,
      liftedShadow: BoxShadow.lerpList(liftedShadow, other.liftedShadow, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      tableHeader: Color.lerp(tableHeader, other.tableHeader, t)!,
    );
  }

  static List<Color> _lerpColors(List<Color> a, List<Color> b, double t) {
    if (a.length != b.length) return t < 0.5 ? a : b;
    return [for (var i = 0; i < a.length; i++) Color.lerp(a[i], b[i], t)!];
  }
}

class TourneezTheme {
  static const seed = Color(0xFF0B6E4F);
  static const secondary = Color(0xFFC45C26);

  /// Trophy accent, used sparingly for titles and first place.
  static const gold = Color(0xFFCB9B2E);

  // Light neutrals carry a trace of the pitch green so nothing reads as
  // sterile grey beside the brand colour.
  static const _surface = Color(0xFFF3F6F3);
  static const _ink = Color(0xFF0F1D16);

  static const _darkSurface = Color(0xFF0A110E);
  static const _darkCard = Color(0xFF151E19);
  static const _darkInk = Color(0xFFE6EDE8);

  // ColorScheme.fromSeed + GoogleFonts resolution are expensive; build once.
  static ThemeData? _lightCache;
  static ThemeData? _darkCache;

  static ThemeData light() => _lightCache ??= _light();

  static ThemeData dark() => _darkCache ??= _dark();

  static ThemeData _light() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.light,
          surface: _surface,
        ).copyWith(
          primary: seed,
          onPrimary: Colors.white,
          primaryContainer: const Color(0xFFD6E9DF),
          onPrimaryContainer: const Color(0xFF053826),
          secondary: secondary,
          onSecondary: Colors.white,
          secondaryContainer: const Color(0xFFF7E0D2),
          onSecondaryContainer: const Color(0xFF53230B),
          tertiary: const Color(0xFF2C6B86),
          tertiaryContainer: const Color(0xFFD7E8F0),
          onTertiaryContainer: const Color(0xFF0C3243),
          surface: _surface,
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: const Color(0xFFFAFCFA),
          surfaceContainer: const Color(0xFFEDF2EE),
          surfaceContainerHigh: const Color(0xFFE7EDE9),
          surfaceContainerHighest: const Color(0xFFE1E9E3),
          outline: _ink.withValues(alpha: 0.16),
          outlineVariant: _ink.withValues(alpha: 0.08),
        );

    return _build(
      scheme: scheme,
      ink: _ink,
      scaffold: _surface,
      card: Colors.white,
      inputFill: Colors.white,
      fabBg: seed,
      tokens: TourneezTokens(
        gold: gold,
        success: const Color(0xFF1C7A54),
        warning: const Color(0xFFB4690E),
        heroGradient: const [Color(0xFFE8F1EB), _surface],
        accentGradient: const [seed, Color(0xFF14855F)],
        cardShadow: [
          BoxShadow(
            color: _ink.withValues(alpha: 0.05),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
          BoxShadow(
            color: _ink.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
        liftedShadow: [
          BoxShadow(
            color: _ink.withValues(alpha: 0.07),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
          BoxShadow(
            color: _ink.withValues(alpha: 0.10),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
        hairline: _ink.withValues(alpha: 0.07),
        tableHeader: const Color(0xFFEDF2EE),
      ),
    );
  }

  static ThemeData _dark() {
    const primary = Color(0xFF45A77D);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
          surface: _darkSurface,
        ).copyWith(
          primary: primary,
          onPrimary: const Color(0xFF00281A),
          primaryContainer: const Color(0xFF14432F),
          onPrimaryContainer: const Color(0xFFBFE6D2),
          secondary: const Color(0xFFE8895A),
          onSecondary: const Color(0xFF3B1704),
          secondaryContainer: const Color(0xFF4A2412),
          onSecondaryContainer: const Color(0xFFFBD9C6),
          tertiary: const Color(0xFF7FB8D1),
          tertiaryContainer: const Color(0xFF1A3C4C),
          onTertiaryContainer: const Color(0xFFCCE5F0),
          surface: _darkSurface,
          surfaceContainerLowest: const Color(0xFF070C0A),
          surfaceContainerLow: const Color(0xFF111A15),
          surfaceContainer: _darkCard,
          surfaceContainerHigh: const Color(0xFF1C2721),
          surfaceContainerHighest: const Color(0xFF24302A),
          outline: _darkInk.withValues(alpha: 0.18),
          outlineVariant: _darkInk.withValues(alpha: 0.09),
        );

    return _build(
      scheme: scheme,
      ink: _darkInk,
      scaffold: _darkSurface,
      card: _darkCard,
      inputFill: const Color(0xFF111A15),
      fabBg: primary,
      tokens: TourneezTokens(
        gold: const Color(0xFFE2B957),
        success: const Color(0xFF4FBE8C),
        warning: const Color(0xFFE0A53F),
        heroGradient: const [Color(0xFF12201A), _darkSurface],
        accentGradient: const [Color(0xFF1C6F51), Color(0xFF2E8F69)],
        cardShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
        liftedShadow: const [
          BoxShadow(
            color: Color(0x80000000),
            blurRadius: 28,
            offset: Offset(0, 14),
          ),
        ],
        hairline: _darkInk.withValues(alpha: 0.09),
        tableHeader: const Color(0xFF1C2721),
      ),
    );
  }

  static ThemeData _build({
    required ColorScheme scheme,
    required Color ink,
    required Color scaffold,
    required Color card,
    required Color inputFill,
    required Color fabBg,
    required TourneezTokens tokens,
  }) {
    final dark = scheme.brightness == Brightness.dark;
    final base = GoogleFonts.dmSansTextTheme(
      dark ? ThemeData.dark().textTheme : ThemeData.light().textTheme,
    ).apply(bodyColor: ink, displayColor: ink);

    // Fraunces carries the display sizes; DM Sans handles everything a user
    // actually reads in bulk.
    final textTheme = base.copyWith(
      displayLarge: TourneezText.display.copyWith(color: ink, fontSize: 48),
      displayMedium: TourneezText.display.copyWith(color: ink, fontSize: 40),
      displaySmall: TourneezText.display.copyWith(color: ink),
      headlineLarge: TourneezText.brand.copyWith(color: ink, fontSize: 30),
      headlineMedium: TourneezText.brand.copyWith(color: ink),
      headlineSmall: TourneezText.heading.copyWith(color: ink),
      titleLarge: TourneezText.section.copyWith(color: ink, fontSize: 19),
      titleMedium: base.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
      ),
      titleSmall: base.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      bodyLarge: base.bodyLarge?.copyWith(height: 1.45),
      bodyMedium: base.bodyMedium?.copyWith(height: 1.45),
      bodySmall: base.bodySmall?.copyWith(height: 1.4),
      labelLarge: base.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
      ),
      labelMedium: base.labelMedium?.copyWith(fontWeight: FontWeight.w600),
      labelSmall: base.labelSmall?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
      ),
    );

    final cardRadius = BorderRadius.circular(TourneezTokens.radiusLg);

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffold,
      canvasColor: scaffold,
      textTheme: textTheme,
      splashFactory: InkSparkle.splashFactory,
      extensions: [tokens],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _SharedAxisTransitionBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: _SharedAxisTransitionBuilder(),
          TargetPlatform.linux: _SharedAxisTransitionBuilder(),
          TargetPlatform.fuchsia: _SharedAxisTransitionBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scaffold,
        surfaceTintColor: Colors.transparent,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        shape: Border(bottom: BorderSide(color: tokens.hairline)),
        titleTextStyle: TourneezText.heading.copyWith(color: ink),
        iconTheme: IconThemeData(color: ink.withValues(alpha: 0.78), size: 22),
        actionsIconTheme: IconThemeData(
          color: ink.withValues(alpha: 0.78),
          size: 22,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: card,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: cardRadius,
          side: BorderSide(color: tokens.hairline),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TourneezTokens.radiusXl),
          side: BorderSide(color: tokens.hairline),
        ),
        titleTextStyle: TourneezText.section.copyWith(color: ink, fontSize: 20),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: ink.withValues(alpha: 0.76),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(TourneezTokens.radiusXl),
          ),
        ),
        dragHandleColor: ink.withValues(alpha: 0.22),
        dragHandleSize: const Size(36, 4),
        showDragHandle: true,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark
            ? const Color(0xFF25332C)
            : const Color(0xFF13241C),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
        actionTextColor: tokens.gold,
        elevation: 6,
        insetPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TourneezTokens.radiusMd),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: fabBg,
        foregroundColor: Colors.white,
        elevation: 3,
        focusElevation: 4,
        hoverElevation: 5,
        highlightElevation: 2,
        extendedPadding: const EdgeInsets.symmetric(horizontal: 20),
        extendedTextStyle: textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TourneezTokens.radiusLg),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: ink.withValues(alpha: 0.6),
        ),
        floatingLabelStyle: textTheme.labelLarge?.copyWith(
          color: scheme.primary,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: ink.withValues(alpha: 0.38),
        ),
        border: _fieldBorder(scheme.outline),
        enabledBorder: _fieldBorder(scheme.outline),
        focusedBorder: _fieldBorder(scheme.primary, width: 1.6),
        errorBorder: _fieldBorder(scheme.error),
        focusedErrorBorder: _fieldBorder(scheme.error, width: 1.6),
        disabledBorder: _fieldBorder(scheme.outline.withValues(alpha: 0.4)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        selectedColor: scheme.primary.withValues(alpha: dark ? 0.26 : 0.14),
        checkmarkColor: scheme.primary,
        side: BorderSide(color: tokens.hairline),
        labelStyle: textTheme.labelLarge?.copyWith(fontSize: 13),
        secondaryLabelStyle: textTheme.labelLarge?.copyWith(fontSize: 13),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TourneezTokens.radiusPill),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          visualDensity: VisualDensity.compact,
          textStyle: WidgetStatePropertyAll(
            textTheme.labelLarge?.copyWith(fontSize: 13),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12),
          ),
          side: WidgetStatePropertyAll(BorderSide(color: scheme.outline)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TourneezTokens.radiusMd),
            ),
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: ink.withValues(alpha: 0.5),
        indicatorColor: scheme.primary,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
        overlayColor: WidgetStatePropertyAll(
          scheme.primary.withValues(alpha: 0.06),
        ),
        labelStyle: textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
        unselectedLabelStyle: textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w500,
          fontSize: 13,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 14.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TourneezTokens.radiusMd),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 14.5),
          side: BorderSide(color: scheme.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TourneezTokens.radiusMd),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 14.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TourneezTokens.radiusSm),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TourneezTokens.radiusMd),
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: cardRadius),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        titleTextStyle: textTheme.titleMedium,
        subtitleTextStyle: textTheme.bodySmall?.copyWith(
          color: ink.withValues(alpha: 0.6),
        ),
        iconColor: ink.withValues(alpha: 0.7),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : (dark ? const Color(0xFF8C9D94) : Colors.white),
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.transparent
              : scheme.outline,
        ),
      ),
      dividerTheme: DividerThemeData(color: tokens.hairline, space: 1),
      popupMenuTheme: PopupMenuThemeData(
        color: card,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TourneezTokens.radiusMd),
          side: BorderSide(color: tokens.hairline),
        ),
        textStyle: textTheme.bodyMedium,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF2B3A33) : const Color(0xFF13241C),
          borderRadius: BorderRadius.circular(TourneezTokens.radiusSm),
        ),
        textStyle: textTheme.labelSmall?.copyWith(color: Colors.white),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        waitDuration: const Duration(milliseconds: 500),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        circularTrackColor: scheme.primary.withValues(alpha: 0.14),
        linearTrackColor: scheme.primary.withValues(alpha: 0.14),
        linearMinHeight: 4,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: scheme.primary,
        inactiveTrackColor: scheme.primary.withValues(alpha: 0.18),
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: 0.12),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        side: BorderSide(color: scheme.outline, width: 1.6),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TourneezTokens.radiusXl),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TourneezTokens.radiusXl),
        ),
      ),
    );
  }

  static OutlineInputBorder _fieldBorder(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(TourneezTokens.radiusMd),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}

/// Fade-through push: the outgoing page dips out while the incoming page
/// fades up from a hair below. Cheaper and calmer than a full slide.
class _SharedAxisTransitionBuilder extends PageTransitionsBuilder {
  const _SharedAxisTransitionBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T>? route,
    BuildContext? context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final entering = CurvedAnimation(
      parent: animation,
      curve: TourneezTokens.curveEmphasized,
      reverseCurve: Curves.easeInCubic,
    );
    final leaving = CurvedAnimation(
      parent: secondaryAnimation,
      curve: TourneezTokens.curveEmphasized,
      reverseCurve: Curves.easeInCubic,
    );

    return FadeTransition(
      opacity: Tween<double>(begin: 1, end: 0).animate(leaving),
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset.zero,
          end: const Offset(0, -0.02),
        ).animate(leaving),
        child: FadeTransition(
          opacity: entering,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.035),
              end: Offset.zero,
            ).animate(entering),
            child: child,
          ),
        ),
      ),
    );
  }
}
