import type { AiSpend, AuditRow, ConfigRow, Metrics } from './types'

export const SAMPLE_LABEL = 'Sample data'

export const sampleSpend: AiSpend = {
  today: {
    day: '2026-12-31',
    spent_usd: 6.42,
    cap_usd: 10,
    alert_usd: 5,
    paused: false,
    alerted: true,
  },
  daily: [
    { day: '2026-12-30', provider: 'openai', model: 'gpt-6.2-sol', kind: 'scan', calls: 84, cost_usd: 0.41 },
    { day: '2026-12-30', provider: 'openai', model: 'gpt-6-luna', kind: 'price', calls: 19, cost_usd: 1.12 },
    { day: '2026-12-31', provider: 'openai', model: 'gpt-6.2-sol', kind: 'scan', calls: 61, cost_usd: 0.33 },
    { day: '2026-12-31', provider: 'google', model: 'web-detection', kind: 'lookup', calls: 40, cost_usd: 0.14 },
    { day: '2026-12-31', provider: 'openai', model: 'gpt-image-2.5-sunburst', kind: 'artwork', calls: 12, cost_usd: 0.16 },
  ],
  monthly: [
    { month: '2026-11', provider: 'openai', model: 'gpt-6.2-sol', kind: 'scan', calls: 910, cost_usd: 4.8 },
    { month: '2026-12', provider: 'openai', model: 'gpt-6.2-sol', kind: 'scan', calls: 1240, cost_usd: 6.55 },
    { month: '2026-12', provider: 'openai', model: 'gpt-6-luna', kind: 'price', calls: 280, cost_usd: 16.4 },
  ],
  per_scan: { scans: 145, cost_usd: 0.74, avg_usd: 0.0051 },
  events: [
    {
      id: 'sample-alert',
      name: 'ai_spend_alert',
      properties: { spent_usd: '5.10', cap_usd: '10' },
      created_at: '2026-12-31T14:12:00Z',
    },
    {
      id: 'sample-paused',
      name: 'ai_spend_paused',
      properties: { spent_usd: '10.02', cap_usd: '10' },
      created_at: '2026-12-18T22:41:00Z',
    },
  ],
}

export const sampleMetrics: Metrics = {
  scans_per_day: [
    { day: '2026-12-29', scans: 42 },
    { day: '2026-12-30', scans: 84 },
    { day: '2026-12-31', scans: 61 },
  ],
  scan_funnel: { sure: 98, choose: 31, unlisted: 22, unknown: 36, other: 0, total: 187 },
  latency: { recorded: 145, avg_ms: 1840, p50_ms: 1620, p95_ms: 3410 },
  ebay: { day: '2026-12-31', timezone: 'America/Los_Angeles', calls: 1260, stop: 4900, refresh_stop: 4000 },
  signups_per_day: [
    { day: '2026-12-29', signups: 7 },
    { day: '2026-12-30', signups: 11 },
    { day: '2026-12-31', signups: 5 },
  ],
  trial_starts: { tracked: false, reason: 'not tracked yet' },
  feed_unlocks_per_day: [
    { day: '2026-12-30', unlocks: 2 },
    { day: '2026-12-31', unlocks: 1 },
  ],
}

export const sampleConfig: ConfigRow[] = [
  {
    key: 'ai_spend_cap',
    value: { daily_usd: 10, alert_usd: 5 },
    visibility: 'private',
    description: 'Shared daily AI spend cap and alert, in USD.',
    updated_by: null,
    updated_at: '2026-12-31T00:00:00Z',
  },
  {
    key: 'daily_scan_limit',
    value: { free: 5, paid: 50 },
    visibility: 'public',
    description: 'Photo scans per person over 24 hours.',
    updated_by: null,
    updated_at: '2026-12-31T00:00:00Z',
  },
  {
    key: 'ebay_daily_stop',
    value: 4900,
    visibility: 'private',
    description: 'eBay searches TimeBox will send in one Pacific day.',
    updated_by: null,
    updated_at: '2026-12-31T00:00:00Z',
  },
  {
    key: 'feed_invite_count',
    value: 3,
    visibility: 'public',
    description: 'Accepted invites that unlock the Feed.',
    updated_by: null,
    updated_at: '2026-12-31T00:00:00Z',
  },
  {
    key: 'free_watch_cap',
    value: 10,
    visibility: 'public',
    description: 'Owned watches a Free plan may keep.',
    updated_by: null,
    updated_at: '2026-12-31T00:00:00Z',
  },
  {
    key: 'photo_search_enabled',
    value: false,
    visibility: 'private',
    description: 'Whether Google photo search may run.',
    updated_by: null,
    updated_at: '2026-12-31T00:00:00Z',
  },
]

export const sampleAudit: AuditRow[] = [
  {
    id: 'sample-audit',
    key: 'free_watch_cap',
    changed_by: 'sample-admin',
    changed_at: '2026-12-30T18:04:00Z',
    old_value: 10,
    new_value: 10,
  },
]
