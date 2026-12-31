import { integer, millis } from '../lib/format'
import type { DayCount, Metrics } from '../lib/types'

export function MetricsPage({ data }: { data: Metrics }) {
  const funnel = data.scan_funnel
  return (
    <div className="stack">
      <section className="cluster">
        <h2>Scans per day</h2>
        <DayTable rows={data.scans_per_day} valueKey="scans" empty="No scans in this window." />
      </section>

      <section className="cluster">
        <h2>Scan outcomes</h2>
        <div className="funnel">
          <FunnelStat label="Sure" value={funnel.sure} />
          <FunnelStat label="Choose" value={funnel.choose} />
          <FunnelStat label="Unlisted" value={funnel.unlisted} />
          <FunnelStat label="Unknown" value={funnel.unknown} />
        </div>
        <p className="faint">{integer(funnel.total)} scans in the last 30 days</p>
      </section>

      <section className="cluster">
        <h2>Scan latency</h2>
        {data.latency.recorded ? (
          <p className="mono">
            {integer(data.latency.recorded)} recorded · avg {millis(data.latency.avg_ms)} · p50 {millis(data.latency.p50_ms)} · p95 {millis(data.latency.p95_ms)}
          </p>
        ) : (
          <p className="muted">No scan latency recorded yet.</p>
        )}
      </section>

      <section className="cluster">
        <h2>eBay quota today</h2>
        <p className="hero" style={{ fontSize: 28 }}>{integer(data.ebay.calls)}</p>
        <p className="muted">
          of {integer(data.ebay.stop)} stop · refresh after {integer(data.ebay.refresh_stop)} · {data.ebay.timezone}
        </p>
      </section>

      <section className="cluster">
        <h2>Signups</h2>
        <DayTable rows={data.signups_per_day} valueKey="signups" empty="No signups in this window." />
      </section>

      <section className="cluster">
        <h2>Trial starts</h2>
        {!data.trial_starts.tracked ? (
          <p className="muted">Not tracked yet</p>
        ) : data.trial_starts.source === 'events.trial_started' ? (
          <>
            <p className="mono">{integer(data.trial_starts.total)} recorded</p>
            <DayTable rows={data.trial_starts.per_day} valueKey="starts" empty="No trial starts in this window." />
          </>
        ) : (
          <p className="muted">{data.trial_starts.note} {integer(data.trial_starts.accounts_with_trial)} accounts.</p>
        )}
      </section>

      <section className="cluster">
        <h2>Feed unlocks</h2>
        <DayTable rows={data.feed_unlocks_per_day} valueKey="unlocks" empty="No Feed unlocks in this window." />
      </section>
    </div>
  )
}

function FunnelStat({ label, value }: { label: string; value: number }) {
  return (
    <div>
      <p className="faint">{label}</p>
      <p className="mono" style={{ fontSize: 28, fontWeight: 700 }}>{integer(value)}</p>
    </div>
  )
}

function DayTable({
  rows,
  valueKey,
  empty,
}: {
  rows: DayCount[]
  valueKey: keyof DayCount
  empty: string
}) {
  if (rows.length === 0) return <p className="muted">{empty}</p>
  return (
    <table>
      <thead>
        <tr>
          <th>Day</th>
          <th className="num">Count</th>
        </tr>
      </thead>
      <tbody>
        {rows.map((row) => (
          <tr key={row.day}>
            <td className="mono">{row.day}</td>
            <td className="num">{integer(Number(row[valueKey] ?? 0))}</td>
          </tr>
        ))}
      </tbody>
    </table>
  )
}
