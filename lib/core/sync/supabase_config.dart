/// The one place the Supabase project is configured.
///
/// Fill these two after the project exists (Dashboard → Project Settings →
/// API). Only the public anon key belongs in the app; the service_role key is
/// never shipped and never leaves the vault.
// Both values below are publishable: the project URL and the anon key that
// ships in every Supabase client. They grant nothing beyond what row-level
// security allows, and no secret (service_role) key is ever stored here.
const String kSupabaseUrl = 'https://spcneohxpbchxobkkxpt.supabase.co';
const String kSupabaseAnonKey = 'sb_publishable_DzTujXQqwB5KippVlAOstQ_T5jHrPlJ';

bool get supabaseConfigured => !kSupabaseUrl.startsWith('REPLACE_ME') && !kSupabaseAnonKey.startsWith('REPLACE_ME');
