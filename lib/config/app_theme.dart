import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// Rajgir Marathon design system: brand crimson + stupa gold on calm neutral surfaces,
/// light and dark palettes that follow the phone, rounded 16–24 px cards and a sporty
/// type scale. Colour tokens are getters, so every screen switches with the phone theme.
class _Palette {
  final Color crimsonPrimary, crimsonHover, crimsonSoft, crimsonBorder;
  final Color stupaGold, stupaGoldDark, stupaGoldLight, stupaGoldBorder;
  final Color obsidianHeadings, charcoalBody, slateMuted, coolGrey, borderLight;
  final Color inputFill, baseCanvas, warmHeritage, surfaceElevated, darkPanel;
  final Color successGreen,
      warningOrange,
      errorRed,
      successSoft,
      warningSoft,
      errorSoft,
      infoSoft;
  const _Palette({
    required this.crimsonPrimary,
    required this.crimsonHover,
    required this.crimsonSoft,
    required this.crimsonBorder,
    required this.stupaGold,
    required this.stupaGoldDark,
    required this.stupaGoldLight,
    required this.stupaGoldBorder,
    required this.obsidianHeadings,
    required this.charcoalBody,
    required this.slateMuted,
    required this.coolGrey,
    required this.borderLight,
    required this.inputFill,
    required this.baseCanvas,
    required this.warmHeritage,
    required this.surfaceElevated,
    required this.darkPanel,
    required this.successGreen,
    required this.warningOrange,
    required this.errorRed,
    required this.successSoft,
    required this.warningSoft,
    required this.errorSoft,
    required this.infoSoft,
  });
}

const _light = _Palette(
  crimsonPrimary: Color(0xFFE31B23),
  crimsonHover: Color(0xFFC4141B),
  crimsonSoft: Color(0xFFFDECEC),
  crimsonBorder: Color(0xFFF9D0D2),
  stupaGold: Color(0xFFC78A12),
  stupaGoldDark: Color(0xFF8A5A00),
  stupaGoldLight: Color(0xFFFDF6E7),
  stupaGoldBorder: Color(0xFFF3E2BD),
  obsidianHeadings: Color(0xFF15120F),
  charcoalBody: Color(0xFF47433F),
  slateMuted: Color(0xFF6E6963),
  coolGrey: Color(0xFF9A9AA6),
  borderLight: Color(0xFFECE7DF),
  inputFill: Color(0xFFF4F1EC),
  baseCanvas: Color(0xFFF8F6F2),
  warmHeritage: Color(0xFFF3EEE6),
  surfaceElevated: Color(0xFFFFFFFF),
  darkPanel: Color(0xFF15151B),
  successGreen: Color(0xFF15803D),
  warningOrange: Color(0xFFB45309),
  errorRed: Color(0xFFC81E1E),
  successSoft: Color(0xFFE8F6EC),
  warningSoft: Color(0xFFFDF1E3),
  errorSoft: Color(0xFFFDECEC),
  infoSoft: Color(0xFFEFF6FF),
);

const _dark = _Palette(
  crimsonPrimary: Color(0xFFFF4047),
  crimsonHover: Color(0xFFFF5C62),
  crimsonSoft: Color(0xFF3A1517),
  crimsonBorder: Color(0xFF5C2226),
  stupaGold: Color(0xFFE5AA3D),
  stupaGoldDark: Color(0xFFF2C46A),
  stupaGoldLight: Color(0xFF2C2312),
  stupaGoldBorder: Color(0xFF4A3B1B),
  obsidianHeadings: Color(0xFFF5F5F7),
  charcoalBody: Color(0xFFCFCFD6),
  slateMuted: Color(0xFF9E9EAA),
  coolGrey: Color(0xFF72727E),
  borderLight: Color(0xFF2C2925),
  inputFill: Color(0xFF201D1A),
  baseCanvas: Color(0xFF0D0C0B),
  warmHeritage: Color(0xFF1B1916),
  surfaceElevated: Color(0xFF181614),
  darkPanel: Color(0xFF25221E),
  successGreen: Color(0xFF4ADE80),
  warningOrange: Color(0xFFFBBF24),
  errorRed: Color(0xFFF87171),
  successSoft: Color(0xFF12291B),
  warningSoft: Color(0xFF2E2310),
  errorSoft: Color(0xFF341517),
  infoSoft: Color(0xFF13203A),
);

class AppTheme {
  static const String fontFamily = 'Inter';

  /// Elegant display serif for page titles and headlines (DM Serif Display, OFL).
  static const String displayFamily = 'DMSerif';

  /// Headline style in the display serif. Serif reads best at regular weight with tight tracking.
  static TextStyle display(double size, {Color? color, double height = 1.12}) =>
      TextStyle(
        fontFamily: displayFamily,
        fontSize: size,
        fontWeight: FontWeight.w400,
        height: height,
        letterSpacing: -0.2,
        color: color ?? obsidianHeadings,
      );

  /// Soft two-layer elevation used by cards: a hairline contact shadow plus a wide, faint ambient one.
  static List<BoxShadow> get softShadow => isDark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x0A15120F),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
          BoxShadow(
            color: Color(0x0F15120F),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ];

  /// Gold hairline for premium surfaces (hero cards, passes).
  static Color get goldHairline =>
      stupaGold.withValues(alpha: isDark ? 0.35 : 0.45);

  /// Set from the phone's brightness in the app builder; every colour token reads it.
  static bool isDark = false;
  static _Palette get _p => isDark ? _dark : _light;

  // Shape scale.
  static const double rSm = 10, rMd = 14, rLg = 20, rXl = 28;

  // Accent.
  static Color get crimsonPrimary => _p.crimsonPrimary;
  static Color get crimsonHover => _p.crimsonHover;
  static Color get crimsonSoft => _p.crimsonSoft;
  static Color get crimsonBorder => _p.crimsonBorder;

  // Gold highlights.
  static Color get stupaGold => _p.stupaGold;
  static Color get stupaGoldDark => _p.stupaGoldDark;
  static Color get stupaGoldLight => _p.stupaGoldLight;
  static Color get stupaGoldBorder => _p.stupaGoldBorder;

  // Ink and surfaces.
  static Color get obsidianHeadings => _p.obsidianHeadings;
  static Color get charcoalBody => _p.charcoalBody;
  static Color get slateMuted => _p.slateMuted;
  static Color get coolGrey => _p.coolGrey;
  static Color get borderLight => _p.borderLight;
  static Color get inputFill => _p.inputFill;
  static Color get baseCanvas => _p.baseCanvas;
  static Color get warmHeritage => _p.warmHeritage;
  static Color get surfaceElevated => _p.surfaceElevated;
  static Color get darkPanel => _p.darkPanel;

  /// Always-dark surface for white text (chips, dark buttons, own chat bubbles).
  static Color get inkSurface =>
      isDark ? const Color(0xFF2C2C36) : const Color(0xFF16161B);

  // Status.
  static Color get successGreen => _p.successGreen;
  static Color get warningOrange => _p.warningOrange;
  static Color get errorRed => _p.errorRed;
  static Color get successSoft => _p.successSoft;
  static Color get warningSoft => _p.warningSoft;
  static Color get errorSoft => _p.errorSoft;
  static Color get infoSoft => _p.infoSoft;

  /// Brand hero gradient (race cards, headers).
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE31B23), Color(0xFF9E0F15), Color(0xFF3A0A0C)],
    stops: [0, 0.55, 1],
  );

  /// Night gradient (passes, badges).
  static const LinearGradient nightGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2A2420), Color(0xFF14110F), Color(0xFF0B0A09)],
    stops: [0, 0.6, 1],
  );

  static BoxDecoration get cardDecoration => BoxDecoration(
    color: surfaceElevated,
    borderRadius: BorderRadius.circular(rLg),
    border: Border.all(color: borderLight),
    boxShadow: softShadow,
  );

  static ThemeData get lightTheme => _build(_light, Brightness.light);
  static ThemeData get darkTheme => _build(_dark, Brightness.dark);

  static TextStyle _t(
    double size,
    FontWeight w,
    Color c, {
    double? height,
    double ls = 0,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontSize: size,
    fontWeight: w,
    color: c,
    height: height,
    letterSpacing: ls,
  );

  static TextStyle _serif(double size, Color c, double height) => TextStyle(
    fontFamily: displayFamily,
    fontSize: size,
    fontWeight: FontWeight.w400,
    height: height,
    letterSpacing: -0.2,
    color: c,
  );

  static ThemeData _build(_Palette p, Brightness b) {
    final dark = b == Brightness.dark;
    final roundedMd = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(rMd),
    );
    OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(rMd),
      borderSide: BorderSide(color: c, width: w),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      fontFamily: fontFamily,
      primaryColor: p.crimsonPrimary,
      scaffoldBackgroundColor: p.baseCanvas,
      canvasColor: p.baseCanvas,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      colorScheme: ColorScheme(
        brightness: b,
        primary: p.crimsonPrimary,
        onPrimary: Colors.white,
        primaryContainer: p.crimsonSoft,
        onPrimaryContainer: p.crimsonPrimary,
        secondary: p.stupaGold,
        onSecondary: Colors.white,
        secondaryContainer: p.stupaGoldLight,
        onSecondaryContainer: p.stupaGoldDark,
        surface: p.surfaceElevated,
        onSurface: p.obsidianHeadings,
        onSurfaceVariant: p.slateMuted,
        surfaceContainerLowest: p.surfaceElevated,
        surfaceContainerLow: p.surfaceElevated,
        surfaceContainer: p.surfaceElevated,
        surfaceContainerHigh: p.inputFill,
        surfaceContainerHighest: p.inputFill,
        outline: p.borderLight,
        outlineVariant: p.borderLight,
        error: p.errorRed,
        onError: Colors.white,
        surfaceTint: Colors.transparent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        indicatorColor: p.crimsonSoft,
        elevation: 0,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 24,
            color: s.contains(WidgetState.selected)
                ? p.crimsonPrimary
                : p.slateMuted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => _t(
            11.5,
            FontWeight.w600,
            s.contains(WidgetState.selected)
                ? p.obsidianHeadings
                : p.slateMuted,
          ),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.baseCanvas,
        foregroundColor: p.obsidianHeadings,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: p.obsidianHeadings),
        titleTextStyle: _serif(23, p.obsidianHeadings, 1.2),
      ),
      cardTheme: CardThemeData(
        color: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(rLg),
          side: BorderSide(color: p.borderLight),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surfaceElevated,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: field(p.borderLight),
        enabledBorder: field(p.borderLight),
        focusedBorder: field(p.crimsonPrimary, 1.6),
        errorBorder: field(p.errorRed),
        focusedErrorBorder: field(p.errorRed, 1.6),
        hintStyle: _t(14, FontWeight.w400, p.coolGrey),
        labelStyle: _t(14, FontWeight.w500, p.slateMuted),
        floatingLabelStyle: _t(14, FontWeight.w600, p.crimsonPrimary),
        prefixIconColor: p.slateMuted,
        suffixIconColor: p.slateMuted,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.crimsonPrimary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: p.borderLight,
          disabledForegroundColor: p.coolGrey,
          elevation: 0,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: roundedMd,
          textStyle: _t(15, FontWeight.w600, Colors.white, ls: 0.2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.crimsonPrimary,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 52),
          shape: roundedMd,
          textStyle: _t(15, FontWeight.w600, Colors.white, ls: 0.2),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.obsidianHeadings,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: BorderSide(color: p.borderLight, width: 1.2),
          shape: roundedMd,
          textStyle: _t(14, FontWeight.w600, p.obsidianHeadings),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.crimsonPrimary,
          shape: roundedMd,
          textStyle: _t(14, FontWeight.w600, p.crimsonPrimary),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: p.obsidianHeadings),
      ),
      dividerTheme: DividerThemeData(
        color: p.borderLight,
        thickness: 1,
        space: 24,
      ),
      textTheme: TextTheme(
        displaySmall: _serif(36, p.obsidianHeadings, 1.08),
        headlineMedium: _serif(30, p.obsidianHeadings, 1.12),
        headlineSmall: _serif(25, p.obsidianHeadings, 1.2),
        titleLarge: _t(19, FontWeight.w600, p.obsidianHeadings, ls: -0.2),
        titleMedium: _t(16, FontWeight.w600, p.obsidianHeadings),
        titleSmall: _t(14, FontWeight.w600, p.obsidianHeadings),
        bodyLarge: _t(15, FontWeight.w400, p.charcoalBody, height: 1.5),
        bodyMedium: _t(14.5, FontWeight.w400, p.charcoalBody, height: 1.45),
        bodySmall: _t(12.5, FontWeight.w400, p.slateMuted, height: 1.4),
        labelLarge: _t(14, FontWeight.w600, p.obsidianHeadings),
        labelMedium: _t(12, FontWeight.w600, p.slateMuted),
        labelSmall: _t(11, FontWeight.w600, p.slateMuted, ls: 0.6),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: dark ? p.obsidianHeadings : Colors.white,
        unselectedLabelColor: p.slateMuted,
        indicator: PillTabIndicator(
          color: dark ? p.darkPanel : p.obsidianHeadings,
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        labelPadding: const EdgeInsets.symmetric(horizontal: 16),
        dividerColor: Colors.transparent,
        splashBorderRadius: BorderRadius.circular(40),
        overlayColor: WidgetStatePropertyAll(
          p.crimsonPrimary.withValues(alpha: 0.06),
        ),
        labelStyle: _t(13.5, FontWeight.w600, p.obsidianHeadings),
        unselectedLabelStyle: _t(13.5, FontWeight.w600, p.slateMuted),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surfaceElevated,
        selectedColor: p.crimsonSoft,
        side: BorderSide(color: p.borderLight),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(40)),
        labelStyle: _t(13, FontWeight.w600, p.charcoalBody),
        secondaryLabelStyle: _t(13, FontWeight.w600, p.crimsonPrimary),
        checkmarkColor: p.crimsonPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(rXl)),
        titleTextStyle: _serif(22, p.obsidianHeadings, 1.2),
        contentTextStyle: _t(14, FontWeight.w400, p.charcoalBody, height: 1.45),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surfaceElevated,
        modalBackgroundColor: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: p.coolGrey.withValues(alpha: 0.5),
        dragHandleSize: const Size(36, 4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(rXl)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark
            ? const Color(0xFF2A2A33)
            : const Color(0xFF16161B),
        contentTextStyle: _t(14, FontWeight.w500, Colors.white),
        actionTextColor: p.stupaGold,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(rMd)),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.crimsonPrimary,
        foregroundColor: Colors.white,
        elevation: 3,
        highlightElevation: 6,
        extendedTextStyle: _t(14, FontWeight.w600, Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(rLg)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.crimsonPrimary,
        linearTrackColor: p.borderLight,
        circularTrackColor: p.borderLight,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.slateMuted,
        textColor: p.obsidianHeadings,
        titleTextStyle: _t(15, FontWeight.w600, p.obsidianHeadings),
        subtitleTextStyle: _t(
          12.5,
          FontWeight.w400,
          p.slateMuted,
          height: 1.35,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        minVerticalPadding: 10,
        shape: roundedMd,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.crimsonPrimary : null,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.crimsonPrimary : null,
        ),
        side: BorderSide(color: p.coolGrey, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.selected) ? p.crimsonPrimary : p.coolGrey,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: p.crimsonSoft,
          selectedForegroundColor: p.crimsonPrimary,
          foregroundColor: p.charcoalBody,
          side: BorderSide(color: p.borderLight),
          textStyle: _t(13, FontWeight.w600, p.charcoalBody),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: 0.15),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(rMd),
          side: BorderSide(color: p.borderLight),
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
      ),
      expansionTileTheme: ExpansionTileThemeData(
        iconColor: p.slateMuted,
        collapsedIconColor: p.slateMuted,
        shape: const Border(),
        collapsedShape: const Border(),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF2A2A33) : const Color(0xFF16161B),
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: _t(12, FontWeight.w500, Colors.white),
      ),
      badgeTheme: BadgeThemeData(backgroundColor: p.crimsonPrimary),
    );
  }
}

/// Rounded "pill" tab indicator inset from the tab bar edges (modern segmented tabs).
class PillTabIndicator extends Decoration {
  final Color color;
  final double vInset;
  const PillTabIndicator({required this.color, this.vInset = 7});

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _PillPainter(this);
}

class _PillPainter extends BoxPainter {
  final PillTabIndicator d;
  _PillPainter(this.d);

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration cfg) {
    final size = cfg.size;
    if (size == null) return;
    final rect = (offset & size).deflate(0).inflate(0);
    final r = Rect.fromLTRB(
      rect.left + 2,
      rect.top + d.vInset,
      rect.right - 2,
      rect.bottom - d.vInset,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, Radius.circular(r.height / 2)),
      Paint()..color = d.color,
    );
  }
}
