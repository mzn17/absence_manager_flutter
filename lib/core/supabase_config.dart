/// Configuration Supabase.
///
/// La clé publishable (ou anon) se trouve dans
/// Supabase > Project Settings > API.
///
/// Vous pouvez aussi lancer l'application sans modifier le code :
/// flutter run --dart-define=SUPABASE_PUBLISHABLE_KEY=votre_cle
class SupabaseConfig {
  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://kwapfaahleknwbpwptsh.supabase.co',
  );

  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_7ITeWhiaHSJxURfZiPjdmA_2Hua3gPB',
  );

  static bool get isConfigured =>
      publishableKey.isNotEmpty &&
      !publishableKey.contains('REPLACE_WITH_YOUR');
}
