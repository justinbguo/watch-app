import { describe, expect, it } from 'vitest'
import { publicSupabaseConfig } from '../../server/public-config.js'

describe('public supabase config', () => {
  it('prefers VITE_ values and falls back to host secrets', () => {
    expect(
      publicSupabaseConfig({
        VITE_SUPABASE_URL: 'https://local.example',
        VITE_SUPABASE_ANON_KEY: 'sb_publishable_local',
        SUPABASE_URL: 'https://hosted.example',
        SUPABASE_ANON_KEY: 'sb_publishable_hosted',
      }),
    ).toEqual({
      url: 'https://local.example',
      anonKey: 'sb_publishable_local',
    })

    expect(
      publicSupabaseConfig({
        SUPABASE_URL: 'https://hosted.example',
        SUPABASE_ANON_KEY: 'sb_publishable_hosted',
      }),
    ).toEqual({
      url: 'https://hosted.example',
      anonKey: 'sb_publishable_hosted',
    })
  })

  it('refuses a service role key', () => {
    expect(
      publicSupabaseConfig({
        SUPABASE_URL: 'https://hosted.example',
        SUPABASE_ANON_KEY: 'sb_secret_nope',
      }),
    ).toEqual({ error: 'The admin app refuses a service role key.' })
  })
})
