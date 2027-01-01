import { createClient, type SupabaseClient } from '@supabase/supabase-js'

let url = import.meta.env.VITE_SUPABASE_URL ?? ''
let anonKey = import.meta.env.VITE_SUPABASE_ANON_KEY ?? ''

export function hasSupabaseConfig(): boolean {
  return Boolean(url && anonKey)
}

export function refusesServiceRoleKey(key: string): boolean {
  return key.includes('service_role') || key.startsWith('sb_secret_')
}

export async function loadSupabaseConfig(): Promise<void> {
  if (hasSupabaseConfig()) {
    if (refusesServiceRoleKey(anonKey)) {
      throw new Error('The admin app refuses a service role key.')
    }
    return
  }

  const response = await fetch('/api/config', { cache: 'no-store' })
  if (!response.ok) {
    return
  }
  const payload = (await response.json()) as { url?: string; anonKey?: string; error?: string }
  if (payload.error) {
    throw new Error(payload.error)
  }
  url = payload.url?.trim() ?? ''
  anonKey = payload.anonKey?.trim() ?? ''
  if (anonKey && refusesServiceRoleKey(anonKey)) {
    url = ''
    anonKey = ''
    throw new Error('The admin app refuses a service role key.')
  }
}

export function createAdminClient(): SupabaseClient {
  if (!url || !anonKey) {
    throw new Error('Set SUPABASE_URL and SUPABASE_ANON_KEY.')
  }
  if (refusesServiceRoleKey(anonKey)) {
    throw new Error('The admin app refuses a service role key.')
  }
  return createClient(url, anonKey, {
    auth: { persistSession: true, autoRefreshToken: true },
  })
}
