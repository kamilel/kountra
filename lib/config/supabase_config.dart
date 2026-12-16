/// Where the app's Supabase project lives.
///
/// The anon (public) key is MEANT to be inside the app: it only identifies
/// the project. What protects the data is row-level security in the
/// database (supabase/03_security.sql). The secret service-role key must
/// NEVER be put here - it lives only in the admin-users Edge Function.
class SupabaseConfig {
  static const url = 'https://ykwrprgrricsfrrfltbc.supabase.co';

  /// Paste from Supabase: Project Settings -> API Keys -> "anon" / "publishable".
  static const anonKey = 'sb_publishable_HfjxeB7k1fcLA9bDdFu1KA_obftWuAW';

  /// Usernames become hidden login emails: jonas -> jonas@production-tracker.app
  static const loginEmailDomain = 'production-tracker.app';
}
