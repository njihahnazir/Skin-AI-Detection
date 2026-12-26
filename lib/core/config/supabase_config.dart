/// Supabase Cloud Analytics Configuration (100% Malaysia PDPA 2010 Compliant).
///
/// HOW TO CONNECT YOUR SUPABASE PROJECT:
/// 1. Create a free project at https://supabase.com
/// 2. Open SQL Editor and run `tools/supabase_pdpa_schema.sql` (sets up the
///    `anonymous_skin_analytics` table + strict INSERT-only Row-Level Security).
/// 3. Copy your Project URL and Publishable / Anon Key from
///    Supabase -> Project Settings -> API, and paste them below (or pass via
///    `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`).
///
/// SECURITY NOTE:
/// It is safe for the public `anon` key to live in a client app ONLY because
/// our SQL schema enforces strict INSERT-only RLS and zero PII/biometrics are
/// ever uploaded — visitors can NEVER read, edit, or delete any rows.
class SupabaseConfig {
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  static const String analyticsTable = 'anonymous_skin_analytics';

  static bool get isConfigured =>
      supabaseUrl.trim().startsWith('https://') &&
      supabaseAnonKey.trim().isNotEmpty;
}
