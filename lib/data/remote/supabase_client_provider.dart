import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vaya/core/config/app_env.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  // Gene - Dec, 23, 2026: fall back to null when supabase init failed at startup
  // if (!AppEnv.isSupabaseConfigured) return null;
  if (!AppEnv.isSupabaseReady) return null;
  return Supabase.instance.client;
});
