export function publicSupabaseConfig(env?: Record<string, string | undefined>):
  | { url: string; anonKey: string }
  | { error: string }
