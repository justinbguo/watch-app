export type PageId = 'spend' | 'metrics' | 'settings' | 'push'

export type SpendRow = {
  day?: string
  month?: string
  provider: string
  model: string
  kind: string
  calls: number
  cost_usd: number
}

export type SpendEvent = {
  id: string
  name: string
  properties: Record<string, unknown>
  created_at: string
}

export type AiSpend = {
  today: {
    day: string
    spent_usd: number
    cap_usd: number
    alert_usd: number
    paused: boolean
    alerted: boolean
  }
  daily: SpendRow[]
  monthly: SpendRow[]
  per_scan: {
    scans: number
    cost_usd: number
    avg_usd: number | null
  }
  events: SpendEvent[]
}

export type DayCount = {
  day: string
  scans?: number
  signups?: number
  unlocks?: number
  starts?: number
}

export type TrialStarts =
  | { tracked: false; reason: string }
  | {
      tracked: true
      source: 'events.trial_started'
      total: number
      per_day: DayCount[]
    }
  | {
      tracked: true
      source: 'entitlements'
      note: string
      accounts_with_trial: number
    }

export type Metrics = {
  scans_per_day: DayCount[]
  scan_funnel: {
    sure: number
    choose: number
    unlisted: number
    unknown: number
    other: number
    total: number
  }
  latency: {
    recorded: number
    avg_ms: number | null
    p50_ms: number | null
    p95_ms: number | null
  }
  ebay: {
    day: string
    timezone: string
    calls: number
    stop: number
    refresh_stop: number
  }
  signups_per_day: DayCount[]
  trial_starts: TrialStarts
  feed_unlocks_per_day: DayCount[]
}

export type ConfigRow = {
  key: string
  value: unknown
  visibility: 'public' | 'private'
  description: string
  updated_by: string | null
  updated_at: string
}

export type AuditRow = {
  id: string
  key: string
  changed_by: string | null
  changed_at: string
  old_value: unknown
  new_value: unknown
}
