// Gene - Dec, 23, 2026: catch global errors and survive failed Supabase init
import 'package:flutter/foundation.dart';
// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vaya/app.dart';
import 'package:vaya/core/config/app_env.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/app_logger.dart';

// Gene - Dec, 6, 2026: bootstrap Vaya with Riverpod, SharedPreferences, and optional Supabase
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Gene - Dec, 23, 2026: log uncaught framework and async errors instead of failing silently
  FlutterError.onError = (details) {
    AppLogger.error(
      'FlutterError',
      details.exceptionAsString(),
      details.exception,
      details.stack,
    );
    if (kDebugMode) {
      FlutterError.presentError(details);
    }
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.error('PlatformError', error.toString(), error, stack);
    return !kDebugMode;
  };

  if (!kDebugMode) {
    ErrorWidget.builder = (_) => const Material(
          color: VayaColors.darkCanvas,
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Something went wrong rendering this view. Restart or go back.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFFF1F5FA),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        );
  }

  /*
  if (AppEnv.isSupabaseConfigured) {
    await Supabase.initialize(
      url: AppEnv.supabaseUrl,
      // Gene - Dec, 6, 2026: use publishableKey instead of deprecated anonKey
      // anonKey: AppEnv.supabaseAnonKey,
      publishableKey: AppEnv.supabaseAnonKey,
    );
  }
  */
  if (AppEnv.isSupabaseConfigured) {
    try {
      await Supabase.initialize(
        url: AppEnv.supabaseUrl,
        publishableKey: AppEnv.supabaseAnonKey,
        // Gene - Dec, 24, 2026: explicitly keep PKCE auth flow enabled
        authOptions: const FlutterAuthClientOptions(
          authFlowType: AuthFlowType.pkce,
        ),
      );
      AppEnv.markSupabaseInitialized(true);
    } catch (e, st) {
      AppEnv.markSupabaseInitialized(false);
      AppLogger.error(
        'Bootstrap',
        'Supabase init failed; running offline',
        e,
        st,
      );
    }
  } else if (AppEnv.hasSupabaseDefines) {
    // Gene - Dec, 24, 2026: fail closed without logging key values when env config is unsafe
    AppEnv.markSupabaseInitialized(false);
    AppLogger.error(
      'Bootstrap',
      'Supabase config rejected: URL must use HTTPS and key must be a public anon or publishable key; running offline',
    );
  }

  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const VayaApp(),
    ),
  );
}

/*
import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Demo',
      theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.deepPurple)),
      home: const MyHomePage(title: 'Flutter Demo Home Page'),
    );
  }
}
*/
