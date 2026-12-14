
import 'package:flutter/material.dart';

import 'core/constants.dart';
import 'core/app_transitions.dart';
import 'data/app_data.dart';
import 'pages/auth/startup_gate.dart';

// ============================================================
// TITIK AWAL APLIKASI
// ============================================================

void main() {
  runApp(const KosFinanceApp());
}

// ============================================================
// APP (konfigurasi tema & halaman awal)
// ============================================================

class KosFinanceApp extends StatelessWidget {
  const KosFinanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'KosFinance',

      // ======================================================
      // GLOBAL APP DATA
      // ======================================================

      builder: (_, child) => AppDataScope(child: child!),

      // ======================================================
      // DESIGN SYSTEM GLOBAL
      // ======================================================

      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',
        scaffoldBackgroundColor: backgroundColor,

// ====================================================
// ANIMASI TRANSISI GLOBAL ANTAR HALAMAN
// ====================================================

pageTransitionsTheme: const PageTransitionsTheme(
  builders: {
    TargetPlatform.android: AppPageTransitionsBuilder(),
    TargetPlatform.iOS: AppPageTransitionsBuilder(),
    TargetPlatform.windows: AppPageTransitionsBuilder(),
    TargetPlatform.macOS: AppPageTransitionsBuilder(),
    TargetPlatform.linux: AppPageTransitionsBuilder(),
    TargetPlatform.fuchsia: AppPageTransitionsBuilder(),
  },
),

        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryGreen,
          brightness: Brightness.light,
        ).copyWith(
          primary: primaryGreen,
          secondary: const Color(0xFF9A7448),
          surface: Colors.white,
        ),

        // ====================================================
        // APP BAR
        // ====================================================

        appBarTheme: const AppBarTheme(
          backgroundColor: inkGreen,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 20,
            letterSpacing: -0.4,
            fontWeight: FontWeight.w700,
          ),
          iconTheme: IconThemeData(
            color: Colors.white,
          ),
        ),

        // ====================================================
        // DRAWER
        // ====================================================

        drawerTheme: const DrawerThemeData(
          backgroundColor: Colors.white,
          elevation: 0,
        ),

        // ====================================================
        // DIVIDER
        // ====================================================

        dividerTheme: const DividerThemeData(
          color: Color(0xFFDDE2DA),
          thickness: 1,
        ),

        // ====================================================
        // TAB BAR
        // ====================================================

        tabBarTheme: const TabBarThemeData(
          labelColor: Colors.white,
          unselectedLabelColor: Color(0xFFBCD4C8),
          indicatorColor: Color(0xFFE6C486),
          dividerColor: Colors.transparent,
        ),

        // ====================================================
        // LIST TILE
        // ====================================================

        listTileTheme: const ListTileThemeData(
          iconColor: primaryGreen,
          contentPadding: EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 3,
          ),
        ),

        // ====================================================
        // CARD
        // ====================================================

        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shadowColor: Colors.black12,
          margin: const EdgeInsets.symmetric(vertical: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(
              color: Color(0xFFE5EAE6),
            ),
          ),
        ),

        // ====================================================
        // FILLED BUTTON
        // ====================================================

        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 46),
            padding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 12,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),

        // ====================================================
        // ELEVATED BUTTON
        // ====================================================

        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(0, 46),
            elevation: 0,
            padding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 12,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),

        // ====================================================
        // OUTLINED BUTTON
        // ====================================================

        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 10,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            side: const BorderSide(
              color: Color(0xFFD5DED7),
            ),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),

        // ====================================================
        // INPUT DECORATION
        // ====================================================

        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),

          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(
              color: Color(0xFFD5DED7),
            ),
          ),

          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(
              color: Color(0xFFD5DED7),
            ),
          ),

          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(
              color: primaryGreen,
              width: 1.5,
            ),
          ),
        ),

        // ====================================================
        // DIALOG
        // ====================================================

        dialogTheme: DialogThemeData(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),

        // ====================================================
        // SNACKBAR
        // ====================================================

        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
        ),
      ),

      // ======================================================
      // HALAMAN AWAL
      // ======================================================

      home: const StartupGate(),
    );
  }
}
