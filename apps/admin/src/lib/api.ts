import type { SupabaseClient } from '@supabase/supabase-js'
import type { AiSpend, AuditRow, ConfigRow, Metrics } from './types'

async function rpc<T>(client: SupabaseClient, name: string, args?: Record<string, unknown>): Promise<T> {
  const { data, error } = await client.rpc(name, args)
  if (error) throw new Error(error.message)
  return data as T
}

export async function fetchIsAdmin(client: SupabaseClient): Promise<boolean> {
  const session = await rpc<{ is_admin: boolean }>(client, 'admin_session')
  return Boolean(session?.is_admin)
}

export function fetchSpend(client: SupabaseClient): Promise<AiSpend> {
  return rpc<AiSpend>(client, 'admin_ai_spend', { p_days: 30 })
}

export function fetchMetrics(client: SupabaseClient): Promise<Metrics> {
  return rpc<Metrics>(client, 'admin_metrics', { p_days: 30 })
}

export function fetchConfig(client: SupabaseClient): Promise<ConfigRow[]> {
  return rpc<ConfigRow[]>(client, 'admin_list_config')
}

export function fetchAudit(client: SupabaseClient): Promise<AuditRow[]> {
  return rpc<AuditRow[]>(client, 'admin_config_audit', { p_limit: 40 })
}

export function updateConfig(client: SupabaseClient, key: string, value: unknown): Promise<ConfigRow> {
  return rpc<ConfigRow>(client, 'admin_update_config', { p_key: key, p_value: value })
}
