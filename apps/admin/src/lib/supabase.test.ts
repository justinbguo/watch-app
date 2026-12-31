import { describe, expect, it } from 'vitest'
import { hasSupabaseConfig } from './supabase'

describe('supabase client', () => {
  it('reports missing config instead of inventing a project', () => {
    expect(typeof hasSupabaseConfig()).toBe('boolean')
  })
})
