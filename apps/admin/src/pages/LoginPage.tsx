import { useState, type FormEvent } from 'react'

export function LoginPage({
  onSubmit,
  error,
}: {
  onSubmit: (email: string, password: string) => Promise<void>
  error: string | null
}) {
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [busy, setBusy] = useState(false)

  async function handleSubmit(event: FormEvent) {
    event.preventDefault()
    setBusy(true)
    try {
      await onSubmit(email, password)
    } finally {
      setBusy(false)
    }
  }

  return (
    <form className="login" onSubmit={handleSubmit}>
      <h1 className="brand">TimeBox admin</h1>
      <p className="muted">Sign in with an allowlisted admin account.</p>
      <input
        type="email"
        autoComplete="username"
        placeholder="Email"
        value={email}
        onChange={(event) => setEmail(event.target.value)}
        required
      />
      <input
        type="password"
        autoComplete="current-password"
        placeholder="Password"
        value={password}
        onChange={(event) => setPassword(event.target.value)}
        required
      />
      {error ? <p className="neg">{error}</p> : null}
      <button className="primary" type="submit" disabled={busy}>
        {busy ? 'Signing in' : 'Sign in'}
      </button>
    </form>
  )
}
