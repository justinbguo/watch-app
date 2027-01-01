import { useEffect, useMemo, useState } from 'react'
import type { Session, SupabaseClient } from '@supabase/supabase-js'
import {
  fetchAudit,
  fetchConfig,
  fetchIsAdmin,
  fetchMetrics,
  fetchSpend,
  updateConfig,
} from './lib/api'
import { SAMPLE_LABEL, sampleAudit, sampleConfig, sampleMetrics, sampleSpend } from './lib/sample'
import { createAdminClient, hasSupabaseConfig, loadSupabaseConfig } from './lib/supabase'
import type { AiSpend, AuditRow, ConfigRow, Metrics, PageId } from './lib/types'
import { LoginPage } from './pages/LoginPage'
import { MetricsPage } from './pages/MetricsPage'
import { PushPage } from './pages/PushPage'
import { SettingsPage } from './pages/SettingsPage'
import { SpendPage } from './pages/SpendPage'

const PAGES: { id: PageId; label: string }[] = [
  { id: 'spend', label: 'AI spend' },
  { id: 'metrics', label: 'Metrics' },
  { id: 'settings', label: 'Settings' },
  { id: 'push', label: 'Push' },
]

function sampleMode(): boolean {
  return new URLSearchParams(window.location.search).has('sample')
}

export default function App() {
  const sample = sampleMode()
  const [configReady, setConfigReady] = useState(sample)
  const [configError, setConfigError] = useState<string | null>(null)
  const client = useMemo(
    () => (!sample && configReady && hasSupabaseConfig() ? createAdminClient() : null),
    [sample, configReady],
  )
  const [page, setPage] = useState<PageId>(() => {
    const hash = window.location.hash.replace('#', '')
    return hash === 'metrics' || hash === 'settings' || hash === 'push' ? hash : 'spend'
  })
  const [session, setSession] = useState<Session | null>(null)
  const [adminUserId, setAdminUserId] = useState<string | null>(null)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    if (sample) return
    let cancelled = false
    loadSupabaseConfig()
      .then(() => {
        if (!cancelled) setConfigReady(true)
      })
      .catch((err: unknown) => {
        if (!cancelled) {
          setConfigError(err instanceof Error ? err.message : 'Could not load admin config')
          setConfigReady(true)
        }
      })
    return () => {
      cancelled = true
    }
  }, [sample])
  const isAdmin = sample || Boolean(session && adminUserId === session.user.id)
  const [spend, setSpend] = useState<AiSpend | null>(sample ? sampleSpend : null)
  const [metrics, setMetrics] = useState<Metrics | null>(sample ? sampleMetrics : null)
  const [config, setConfig] = useState<ConfigRow[]>(sample ? sampleConfig : [])
  const [audit, setAudit] = useState<AuditRow[]>(sample ? sampleAudit : [])

  useEffect(() => {
    if (!client) return
    client.auth.getSession().then(({ data }) => setSession(data.session))
    const { data } = client.auth.onAuthStateChange((_event, next) => setSession(next))
    return () => data.subscription.unsubscribe()
  }, [client])

  useEffect(() => {
    if (!client || !session) {
      return
    }
    let cancelled = false
    fetchIsAdmin(client)
      .then(async (admin) => {
        if (cancelled) return
        setAdminUserId(admin ? session.user.id : null)
        if (!admin) {
          setError('This account is not on the admin allowlist.')
          return
        }
        setError(null)
        const [nextSpend, nextMetrics, nextConfig, nextAudit] = await Promise.all([
          fetchSpend(client),
          fetchMetrics(client),
          fetchConfig(client),
          fetchAudit(client),
        ])
        if (cancelled) return
        setSpend(nextSpend)
        setMetrics(nextMetrics)
        setConfig(nextConfig)
        setAudit(nextAudit)
      })
      .catch((err: unknown) => {
        if (!cancelled) setError(err instanceof Error ? err.message : 'Could not load admin data')
      })
    return () => {
      cancelled = true
    }
  }, [client, session, sample])

  if (sample) {
    return (
      <Dashboard
        page={page}
        setPage={setPage}
        sample
        spend={spend}
        metrics={metrics}
        config={config}
        audit={audit}
      />
    )
  }

  if (!configReady) {
    return (
      <main className="login">
        <h1 className="brand">TimeBox admin</h1>
        <p className="muted">Loading…</p>
      </main>
    )
  }

  if (configError || !hasSupabaseConfig() || !client) {
    return (
      <main className="login">
        <h1 className="brand">TimeBox admin</h1>
        <p className="muted">
          {configError ?? 'Set SUPABASE_URL and SUPABASE_ANON_KEY, then reload.'}
        </p>
      </main>
    )
  }

  if (!session) {
    return (
      <LoginPage
        error={error}
        onSubmit={async (email, password) => {
          setError(null)
          const { error: signInError } = await client.auth.signInWithPassword({ email, password })
          if (signInError) setError(signInError.message)
        }}
      />
    )
  }

  if (!isAdmin) {
    return (
      <main className="login">
        <h1 className="brand">TimeBox admin</h1>
        <p className="muted">{error ?? 'Checking access…'}</p>
        <button className="ghost" type="button" onClick={() => client.auth.signOut()}>
          Sign out
        </button>
      </main>
    )
  }

  return (
    <Dashboard
      page={page}
      setPage={setPage}
      spend={spend}
      metrics={metrics}
      config={config}
      audit={audit}
      client={client}
      onReload={async () => {
        const [nextConfig, nextAudit] = await Promise.all([fetchConfig(client), fetchAudit(client)])
        setConfig(nextConfig)
        setAudit(nextAudit)
      }}
    />
  )
}

function Dashboard({
  page,
  setPage,
  sample,
  spend,
  metrics,
  config,
  audit,
  client,
  onReload,
}: {
  page: PageId
  setPage: (page: PageId) => void
  sample?: boolean
  spend: AiSpend | null
  metrics: Metrics | null
  config: ConfigRow[]
  audit: AuditRow[]
  client?: SupabaseClient
  onReload?: () => Promise<void>
}) {
  return (
    <div className="app">
      <header className="top">
        <div>
          <h1 className="brand">TimeBox admin</h1>
          {sample ? <p className="sample">{SAMPLE_LABEL}</p> : <p className="faint">Internal</p>}
        </div>
        {client ? (
          <button className="signout" type="button" onClick={() => client.auth.signOut()}>
            Sign out
          </button>
        ) : null}
      </header>
      <nav className="nav">
        {PAGES.map((item) => (
          <button
            key={item.id}
            type="button"
            aria-current={page === item.id ? 'page' : undefined}
            onClick={() => {
              window.location.hash = item.id
              setPage(item.id)
            }}
          >
            {item.label}
          </button>
        ))}
      </nav>
      {page === 'spend' && spend ? <SpendPage data={spend} /> : null}
      {page === 'metrics' && metrics ? <MetricsPage data={metrics} /> : null}
      {page === 'settings' ? (
        <SettingsPage
          rows={config}
          audit={audit}
          readOnly={sample}
          onSave={
            client && onReload
              ? async (key, value) => {
                  await updateConfig(client, key, value)
                  await onReload()
                }
              : undefined
          }
        />
      ) : null}
      {page === 'push' ? <PushPage /> : null}
    </div>
  )
}
