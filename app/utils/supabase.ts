import { createClient, type SupabaseClient } from '@supabase/supabase-js';

let client: SupabaseClient | null = null;

export function useSupabase(): SupabaseClient {
  if (client) return client;
  const config = useRuntimeConfig();
  const url = config.public.supabaseUrl as string | undefined;
  const key = config.public.supabaseAnonKey as string | undefined;
  if (!url || !key) {
    throw new Error('Supabase configuration is missing');
  }
  client = createClient(url, key, {
    auth: {
      persistSession: true,
      autoRefreshToken: true,
      detectSessionInUrl: false,
    },
  });
  return client;
}
