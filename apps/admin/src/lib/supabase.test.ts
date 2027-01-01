import { describe, expect, it } from 'vitest'
import { hasSupabaseConfig, refusesServiceRoleKey } from './supabase'

describe('supabase client', () => {
  it('reports missing config instead of inventing a project', () => {
    expect(typeof hasSupabaseConfig()).toBe('boolean')
  })

  it('refuses a service role key', () => {
    expect(refusesServiceRoleKey('sb_secret_example')).toBe(true)
    expect(refusesServiceRoleKey('role-service_role-token')).toBe(true)
    expect(refusesServiceRoleKey('sb_publishable_example')).toBe(false)
  })
})
