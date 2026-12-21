import 'package:flutter/material.dart';

const _seed = Color(0xFF1D6E58);
const dashboardInk = Color(0xFF172521);
const dashboardMint = Color(0xFFBDE9D7);

ThemeData buildTheme(Brightness brightness) {
  final light = brightness == Brightness.light;
  final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness).copyWith(
    surface: light ? Colors.white : const Color(0xFF182420),
    onSurface: light ? dashboardInk : const Color(0xFFECF6F1),
    outlineVariant: light ? const Color(0xFFDDE3DF) : const Color(0xFF3B4B44),
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: light ? const Color(0xFFF3F4F1) : const Color(0xFF101814),
    appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, scrolledUnderElevation: 0),
    textTheme: base.textTheme.copyWith(
      headlineLarge: base.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.8),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
      titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    ),
    cardTheme: CardThemeData(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(backgroundColor: scheme.surface),
    listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
  );
}

/// One stable colour per category, readable in light and dark themes.
const categoryColors = <String, Color>{
  'food': Color(0xFFE76F51),
  'groceries': Color(0xFF2A9D8F),
  'transport': Color(0xFF457B9D),
  'shopping': Color(0xFFB5838D),
  'utilities': Color(0xFF8D99AE),
  'subscriptions': Color(0xFF7B2CBF),
  'health': Color(0xFF2B9348),
  'entertainment': Color(0xFFF4A261),
  'transfers': Color(0xFF6C757D),
  'income': Color(0xFF168AAD),
  'other': Color(0xFF9C6644),
  'unknown': Color(0xFFADB5BD),
};

const categoryIcons = <String, IconData>{
  'food': Icons.restaurant,
  'groceries': Icons.local_grocery_store,
  'transport': Icons.directions_car,
  'shopping': Icons.shopping_bag,
  'utilities': Icons.bolt,
  'subscriptions': Icons.autorenew,
  'health': Icons.local_hospital,
  'entertainment': Icons.movie,
  'transfers': Icons.swap_horiz,
  'income': Icons.savings,
  'other': Icons.category,
  'unknown': Icons.help_outline,
};

Color colorFor(String? category) => categoryColors[category ?? 'unknown'] ?? categoryColors['unknown']!;
IconData iconFor(String? category) => categoryIcons[category ?? 'unknown'] ?? Icons.help_outline;
