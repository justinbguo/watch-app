import { compactUsd, integer, money, when } from '../lib/format'
import type { AiSpend } from '../lib/types'

export function SpendPage({ data }: { data: AiSpend }) {
  const today = data.today
  return (
    <div className="stack">
      <section className="cluster">
        <p className="muted">Today against the daily cap</p>
        <p className="hero">{money(today.spent_usd)}</p>
        <p className={today.paused ? 'neg' : 'muted'}>
          {today.paused ? 'Paused' : today.alerted ? 'Alert' : 'Open'}
          {' · '}
          cap {money(today.cap_usd)} · alert {money(today.alert_usd)}
        </p>
      </section>

      <section className="cluster">
        <h2>Cost per scan</h2>
        <p className="mono">
          {integer(data.per_scan.scans)} scans · {compactUsd(data.per_scan.cost_usd)} total · {compactUsd(data.per_scan.avg_usd)} average
        </p>
      </section>

      <SpendTable title="Daily cost by provider and model" rows={data.daily} stamp="day" />
      <SpendTable title="Monthly cost by provider and model" rows={data.monthly} stamp="month" />

      <section className="cluster">
        <h2>Spend alerts</h2>
        {data.events.length === 0 ? (
          <p className="muted">No ai_spend_alert or ai_spend_paused events yet.</p>
        ) : (
          <table>
            <thead>
              <tr>
                <th>When</th>
                <th>Event</th>
                <th className="num">Spent</th>
              </tr>
            </thead>
            <tbody>
              {data.events.map((event) => (
                <tr key={event.id}>
                  <td>{when(event.created_at)}</td>
                  <td>{event.name === 'ai_spend_paused' ? 'Paused' : 'Alert'}</td>
                  <td className="num">{String(event.properties.spent_usd ?? '—')}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </section>
    </div>
  )
}

function SpendTable({
  title,
  rows,
  stamp,
}: {
  title: string
  rows: AiSpend['daily']
  stamp: 'day' | 'month'
}) {
  return (
    <section className="cluster">
      <h2>{title}</h2>
      {rows.length === 0 ? (
        <p className="muted">No AI calls in this window.</p>
      ) : (
        <table>
          <thead>
            <tr>
              <th>{stamp === 'day' ? 'Day' : 'Month'}</th>
              <th>Provider</th>
              <th>Model</th>
              <th>Kind</th>
              <th className="num">Calls</th>
              <th className="num">Cost</th>
            </tr>
          </thead>
          <tbody>
            {rows.map((row, index) => (
              <tr key={`${row.provider}-${row.model}-${row.kind}-${row.day ?? row.month}-${index}`}>
                <td className="mono">{row.day ?? row.month}</td>
                <td>{row.provider}</td>
                <td>{row.model}</td>
                <td>{row.kind}</td>
                <td className="num">{integer(row.calls)}</td>
                <td className="num">{compactUsd(row.cost_usd)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </section>
  )
}
