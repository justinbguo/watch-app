import { useState } from 'react'
import { jsonPreview, parseConfigInput, when } from '../lib/format'
import type { AuditRow, ConfigRow } from '../lib/types'

export function SettingsPage({
  rows,
  audit,
  onSave,
  readOnly,
}: {
  rows: ConfigRow[]
  audit: AuditRow[]
  onSave?: (key: string, value: unknown) => Promise<void>
  readOnly?: boolean
}) {
  return (
    <div className="stack settings">
      <section className="cluster">
        <h2>Runtime settings</h2>
        <p className="muted">
          These values are stored in app_config. Scans, prices, and the iOS app still read the current hardcoded and private-table values until the follow-up wiring lands.
        </p>
        {rows.map((row) => (
          <ConfigEditor key={row.key} row={row} onSave={onSave} readOnly={readOnly} />
        ))}
      </section>

      <section className="cluster">
        <h2>Audit log</h2>
        {audit.length === 0 ? (
          <p className="muted">No changes yet.</p>
        ) : (
          <table>
            <thead>
              <tr>
                <th>When</th>
                <th>Key</th>
                <th>Old</th>
                <th>New</th>
              </tr>
            </thead>
            <tbody>
              {audit.map((entry) => (
                <tr key={entry.id}>
                  <td>{when(entry.changed_at)}</td>
                  <td>{entry.key}</td>
                  <td className="mono">{jsonPreview(entry.old_value)}</td>
                  <td className="mono">{jsonPreview(entry.new_value)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </section>
    </div>
  )
}

function ConfigEditor({
  row,
  onSave,
  readOnly,
}: {
  row: ConfigRow
  onSave?: (key: string, value: unknown) => Promise<void>
  readOnly?: boolean
}) {
  const [draft, setDraft] = useState(jsonPreview(row.value))
  const [status, setStatus] = useState<string | null>(null)

  return (
    <div className="row">
      <div className="cluster" style={{ flex: 1 }}>
        <p>{labelFor(row.key)}</p>
        <p className="faint">{row.visibility} · {row.description}</p>
        <textarea
          rows={typeof row.value === 'object' ? 3 : 1}
          value={draft}
          disabled={readOnly}
          onChange={(event) => setDraft(event.target.value)}
        />
        {status ? <p className="faint">{status}</p> : null}
      </div>
      {!readOnly && onSave ? (
        <button
          className="ghost"
          type="button"
          onClick={async () => {
            try {
              await onSave(row.key, parseConfigInput(draft))
              setStatus('Saved')
            } catch (error) {
              setStatus(error instanceof Error ? error.message : 'Could not save')
            }
          }}
        >
          Save
        </button>
      ) : null}
    </div>
  )
}

function labelFor(key: string): string {
  switch (key) {
    case 'free_watch_cap':
      return 'Free watch cap'
    case 'daily_scan_limit':
      return 'Daily scan limit'
    case 'ai_spend_cap':
      return 'AI spend cap'
    case 'photo_search_enabled':
      return 'Photo search'
    case 'feed_invite_count':
      return 'Feed invite count'
    case 'ebay_daily_stop':
      return 'eBay daily stop'
    default:
      return key
  }
}
