import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'screens/login_screen.dart';
import 'screens/projects_screen.dart';
import 'services/auth_service.dart';

// ─── Design tokens ─────────────────────────────────────────────────────────────
const _bg       = Color(0xFF060A0F);
const _surface  = Color(0xFF0C1218);
const _surface2 = Color(0xFF111A24);
const _border   = Color(0xFF1A3040);
const _cyan     = Color(0xFF00E5FF);
const _pink     = Color(0xFFFF2D78);
const _textHi   = Color(0xFFE8F4FF);
const _textMid  = Color(0xFF6B9AAF);
const _textLo   = Color(0xFF243040);
// ───────────────────────────────────────────────────────────────────────────────

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');

  final supabaseUrl = dotenv.env['SUPABASE_URL'];
  final supabaseAnonKey = dotenv.env['SUPABASE_ANON_KEY'];
  if (supabaseUrl == null || supabaseUrl.isEmpty) {
    throw StateError('Falta SUPABASE_URL en .env');
  }
  if (supabaseAnonKey == null || supabaseAnonKey.isEmpty) {
    throw StateError('Falta SUPABASE_ANON_KEY en .env');
  }

  // Suppress RealtimeSubscribeException globally.
  // Supabase Realtime throws this on WebSocket drops (code 1006 = abnormal
  // closure). The connection auto-reconnects; StreamBuilders keep last data.
  PlatformDispatcher.instance.onError = (error, stack) {
    if (error is RealtimeSubscribeException) return true;
    return false;
  };

  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
  );

  await initializeDateFormatting('es');

  runApp(const ProviderScope(child: ReqAIApp()));
}

class ReqAIApp extends ConsumerWidget {
  const ReqAIApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'ReqAI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: const ColorScheme.dark(
          primary: _cyan,
          onPrimary: Color(0xFF000000),
          secondary: _pink,
          onSecondary: Color(0xFFFFFFFF),
          surface: _surface,
          onSurface: _textHi,
          surfaceContainerHighest: _surface2,
          onSurfaceVariant: _textMid,
          primaryContainer: Color(0xFF00192A),
          onPrimaryContainer: _cyan,
          error: _pink,
          outline: _border,
          shadow: Color(0xFF000000),
        ),
        scaffoldBackgroundColor: _bg,
        useMaterial3: true,
        textTheme: GoogleFonts.exo2TextTheme(
          ThemeData.dark().textTheme.apply(
            bodyColor: _textHi,
            displayColor: _textHi,
          ),
        ).copyWith(
          headlineLarge: GoogleFonts.orbitron(
            color: _cyan,
            fontWeight: FontWeight.w700,
            letterSpacing: 3,
            fontSize: 28,
          ),
          headlineMedium: GoogleFonts.orbitron(
            color: _textHi,
            fontWeight: FontWeight.w600,
            letterSpacing: 2,
            fontSize: 20,
          ),
          titleLarge: GoogleFonts.exo2(
            color: _textHi,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            fontSize: 18,
          ),
          titleMedium: GoogleFonts.exo2(
            color: _textHi,
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
          bodyLarge: GoogleFonts.exo2(color: _textHi, fontSize: 15),
          bodyMedium: GoogleFonts.exo2(color: _textMid, fontSize: 13),
          bodySmall: GoogleFonts.exo2(color: _textLo, fontSize: 11, letterSpacing: 0.3),
          labelSmall: GoogleFonts.exo2(
            color: _textMid,
            fontSize: 10,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w500,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: _border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: _border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: _cyan, width: 1.5),
          ),
          filled: true,
          fillColor: _surface,
          labelStyle: GoogleFonts.exo2(color: _textMid, fontSize: 13),
          prefixIconColor: _cyan,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
        cardTheme: CardThemeData(
          color: _surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: _border),
          ),
          margin: EdgeInsets.zero,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: _bg,
          foregroundColor: _cyan,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          titleTextStyle: GoogleFonts.orbitron(
            color: _cyan,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 2,
          ),
          iconTheme: const IconThemeData(color: _cyan),
          shape: const Border(
            bottom: BorderSide(color: _border, width: 0.5),
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: _cyan,
          foregroundColor: Color(0xFF000000),
          elevation: 0,
          shape: StadiumBorder(),
        ),
        dividerTheme: const DividerThemeData(color: _border, thickness: 0.5),
        iconTheme: const IconThemeData(color: _cyan),
        dialogTheme: DialogThemeData(
          backgroundColor: _surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: _border),
          ),
          titleTextStyle: GoogleFonts.exo2(
            color: _textHi,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: _surface,
          selectedItemColor: _cyan,
          unselectedItemColor: _textMid,
          elevation: 0,
          type: BottomNavigationBarType.fixed,
        ),
        drawerTheme: const DrawerThemeData(
          backgroundColor: _surface,
          scrimColor: Colors.transparent,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _cyan,
            foregroundColor: Colors.black,
            textStyle: GoogleFonts.exo2(
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
              fontSize: 13,
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: _cyan,
            side: const BorderSide(color: _border),
            textStyle: GoogleFonts.exo2(
              fontWeight: FontWeight.w600,
              letterSpacing: 1,
              fontSize: 13,
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: _surface2,
          contentTextStyle: GoogleFonts.exo2(color: _textHi),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: const BorderSide(color: _border),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      ),
      home: ref.watch(authStateProvider).when(
        data: (user) => user != null
            ? const ProjectsScreen()
            : const LoginScreen(),
        loading: () => const Scaffold(
          backgroundColor: Color(0xFF080C10),
          body: Center(
            child: CircularProgressIndicator(color: Color(0xFF00CFFF)),
          ),
        ),
        error: (_, __) => const LoginScreen(),
      ),
    );
  }
}
