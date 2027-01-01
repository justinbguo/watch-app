/** Publishable Supabase values only. Never return a service role key. */
export function publicSupabaseConfig(env = process.env) {
  const url = firstNonEmpty(env.VITE_SUPABASE_URL, env.SUPABASE_URL)
  const anonKey = firstNonEmpty(env.VITE_SUPABASE_ANON_KEY, env.SUPABASE_ANON_KEY)
  if (anonKey.includes('service_role') || anonKey.startsWith('sb_secret_')) {
    return { error: 'The admin app refuses a service role key.' }
  }
  return { url, anonKey }
}

function firstNonEmpty(...values) {
  for (const value of values) {
    if (typeof value === 'string' && value.trim()) return value.trim()
  }
  return ''
}
