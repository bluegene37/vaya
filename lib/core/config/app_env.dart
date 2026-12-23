// Runtime environment configuration supplied via --dart-define.
// Keeps secrets and project URLs out of source control.
abstract final class AppEnv {
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');
  // Gene - Dec, 23, 2026: optional tile server override and supabase init flag
  static const String customTileUrlTemplate =
      String.fromEnvironment('TILE_URL_TEMPLATE');
  static const String customTileAttribution =
      String.fromEnvironment('TILE_ATTRIBUTION');

  static bool _supabaseInitialized = false;

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static bool get isSupabaseReady =>
      isSupabaseConfigured && _supabaseInitialized;

  static bool get hasCustomTileServer => customTileUrlTemplate.isNotEmpty;

  static void markSupabaseInitialized(bool value) {
    _supabaseInitialized = value;
  }
}

/*
abstract final class AppEnv {
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
*/
