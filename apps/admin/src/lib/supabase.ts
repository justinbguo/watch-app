import { createClient, type SupabaseClient } from '@supabase/supabase-js'

const url = import.meta.env.VITE_SUPABASE_URL
const anonKey = import.meta.env.VITE_SUPABASE_ANON_KEY

export function hasSupabaseConfig(): boolean {
  return Boolean(url && anonKey)
}

export function createAdminClient(): SupabaseClient {
  if (!url || !anonKey) {
    throw new Error('Set VITE_SUPABASE_URL and VITE_SUPABASE_ANON_KEY.')
  }
  if (anonKey.includes('service_role') || anonKey.startsWith('sb_secret_')) {
    throw new Error('The admin app refuses a service role key.')
  }
  return createClient(url, anonKey, {
    auth: { persistSession: true, autoRefreshToken: true },
  })
}
