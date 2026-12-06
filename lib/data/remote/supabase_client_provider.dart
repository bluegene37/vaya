import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vaya/core/config/app_env.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  if (!AppEnv.isSupabaseConfigured) return null;
  return Supabase.instance.client;
});
