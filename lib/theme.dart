import 'package:flutter/material.dart';

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final s =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF6750A4),
        brightness: b,
      ).copyWith(
        primary: dark ? const Color(0xFFC3B4F5) : const Color(0xFF57449B),
        onPrimary: dark ? const Color(0xFF241A4C) : Colors.white,
        primaryContainer: dark
            ? const Color(0xFF332B54)
            : const Color(0xFFEAE5F8),
        onPrimaryContainer: dark
            ? const Color(0xFFDCD2FB)
            : const Color(0xFF3B2D74),
        surface: dark ? const Color(0xFF131217) : const Color(0xFFF5F4F8),
        surfaceContainerLowest: dark ? const Color(0xFF1D1C23) : Colors.white,
        surfaceContainerLow: dark ? const Color(0xFF1D1C23) : Colors.white,
        surfaceContainer: dark ? const Color(0xFF1D1C23) : Colors.white,
        surfaceContainerHigh: dark ? const Color(0xFF24232B) : Colors.white,
        surfaceContainerHighest: dark
            ? const Color(0xFF2C2A34)
            : const Color(0xFFECEAF1),
        onSurface: dark ? const Color(0xFFEDEBF2) : const Color(0xFF1C1A23),
        onSurfaceVariant: dark
            ? const Color(0xFFB4B0C0)
            : const Color(0xFF5D586B),
        outline: dark ? const Color(0xFF9A96A6) : const Color(0xFF6D687B),
        outlineVariant: dark
            ? const Color(0xFF34323D)
            : const Color(0xFFE2DFE9),
        error: dark ? const Color(0xFFF2938C) : const Color(0xFFBF3A35),
      );
  final r14 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  OutlineInputBorder line(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: c, width: w),
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: s,
    fontFamily: 'Pretendard',
    scaffoldBackgroundColor: s.surface,
    splashFactory: InkSparkle.splashFactory,
  );
  return base.copyWith(
    appBarTheme: AppBarTheme(
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: s.surface,
      titleTextStyle: base.textTheme.titleLarge?.copyWith(
        fontSize: 19,
        fontWeight: FontWeight.w800,
        letterSpacing: -.6,
        color: s.onSurface,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: s.outlineVariant,
      space: 1,
      thickness: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: s.surfaceContainerLowest,
      border: line(s.outlineVariant),
      enabledBorder: line(s.outlineVariant),
      focusedBorder: line(s.primary, 1.6),
      errorBorder: line(s.error),
      hintStyle: TextStyle(color: s.outline.withValues(alpha: .75)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: r14,
        minimumSize: const Size(64, 48),
        textStyle: const TextStyle(
          fontFamily: 'Pretendard',
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: -.2,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: r14,
        textStyle: const TextStyle(
          fontFamily: 'Pretendard',
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: r14,
        minimumSize: const Size(64, 48),
        side: BorderSide(color: s.outlineVariant),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 66,
      elevation: 0,
      backgroundColor: s.surfaceContainerLowest,
      indicatorColor: s.primaryContainer,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (st) => TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: st.contains(WidgetState.selected)
              ? s.primary
              : s.onSurfaceVariant,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (st) => IconThemeData(
          size: 23,
          color: st.contains(WidgetState.selected)
              ? s.primary
              : s.onSurfaceVariant,
        ),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: dark ? const Color(0xFF6E5BB8) : const Color(0xFF57449B),
      foregroundColor: Colors.white,
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: s.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      titleTextStyle: base.textTheme.titleMedium?.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: s.onSurface,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: s.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: s.outlineVariant,
      constraints: const BoxConstraints(maxWidth: 520),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        visualDensity: VisualDensity.standard,
        shape: WidgetStatePropertyAll(r14),
        side: WidgetStatePropertyAll(BorderSide(color: s.outlineVariant)),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(
            fontFamily: 'Pretendard',
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected)
              ? s.primaryContainer
              : s.surfaceContainerLowest,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected)
              ? s.onPrimaryContainer
              : s.onSurfaceVariant,
        ),
      ),
    ),
    listTileTheme: ListTileThemeData(
      minVerticalPadding: 12,
      iconColor: s.onSurfaceVariant,
      titleTextStyle: base.textTheme.bodyLarge?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: -.2,
        color: s.onSurface,
      ),
      subtitleTextStyle: base.textTheme.bodySmall?.copyWith(
        fontSize: 13,
        color: s.onSurfaceVariant,
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      },
    ),
  );
}
