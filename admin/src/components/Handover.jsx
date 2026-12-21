import { useEffect, useState } from 'react'
import './Handover.css'

function expiry(date) {
  return new Intl.DateTimeFormat('en-MY', {
    dateStyle: 'medium', timeStyle: 'short', timeZone: 'Asia/Kuala_Lumpur',
  }).format(new Date(date)) + ' MYT'
}

export function HandoverPanel({ portal, selected, clear }) {
  const [pending, setPending] = useState(null)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [attempt, setAttempt] = useState(0)
  useEffect(() => {
    let active = true
    portal.handover.list().then(({ outgoing }) => {
      if (active) setPending(outgoing)
    }).catch(() => { if (active) setError('Could not load invitations. Check your connection and database migration.') })
    return () => { active = false }
  }, [portal, attempt])

  async function change(operation) {
    setBusy(true)
    setError('')
    try {
      await operation()
      clear()
      setPending(null)
      setAttempt(v => v + 1)
    } catch (e) {
      setError(e.code === 'RECENT_LOGIN_REQUIRED'
        ? 'For safety, sign out and sign in again before inviting a successor.'
        : 'Could not confirm the change. Refresh to check the current invitation and account status.')
    } finally {
      setBusy(false)
    }
  }

  if (pending?.length === 0 && !selected && !error) return null
  return (
    <section className="handover" aria-label="Super Admin handover">
      <h3>Super Admin handover</h3>
      {pending === null && !error && <p role="status">Checking invitations…</p>}
      {pending?.map(offer => (
        <div key={offer.id}>
          <p>Waiting for <strong>{offer.recipientEmail}</strong> until {expiry(offer.expiresAt)}.</p>
          <p>Ask them to sign in to this portal and accept. You keep access until then. No email is sent.</p>
          <button disabled={busy} onClick={() => change(() => portal.handover.cancel(offer.id))}>Cancel invitation</button>
        </div>
      ))}
      {pending?.length === 0 && selected && (
        <form key={selected.id} onSubmit={e => { e.preventDefault(); change(() => portal.handover.invite(selected.id)) }}>
          <p>Transfer your access to <strong>{selected.name} ({selected.email})</strong>?</p>
          <p>After acceptance you become a student and lose access to this portal. Your planner data stays with you. The invitation expires in 24 hours.</p>
          <label><input type="checkbox" required /> I verified this person and agree to give up my access.</label>
          <div>
            <button type="button" disabled={busy} onClick={clear}>Back</button>
            <button className="handover-primary" disabled={busy}>Confirm invitation</button>
          </div>
        </form>
      )}
      {error && <p role="alert">{error} <button disabled={busy} onClick={() => {
        setPending(null); setError(''); setAttempt(v => v + 1)
      }}>Refresh</button></p>}
    </section>
  )
}

export function AcceptHandover({ portal }) {
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  async function accept(id) {
    setBusy(true)
    try {
      await portal.accept(id)
      portal.finish()
    } catch {
      setError('Unable to confirm the transfer. Sign in again to check your role and invitation.')
      setBusy(false)
    }
  }
  return (
    <main className="handover-wrap">
      <section className="handover">
        <h1>Accept Super Admin access</h1>
        <p>Signed in as <strong>{portal.profile.email}</strong>. Accept only if you are the agreed successor. You will manage accounts, facilities and activity history.</p>
        {portal.incoming.map(offer => (
          <div key={offer.id}>
            <p><strong>{offer.adminEmail}</strong> will lose administrator access immediately when you accept. Expires {expiry(offer.expiresAt)}.</p>
            <button className="handover-primary" disabled={busy} onClick={() => accept(offer.id)}>Accept transfer</button>
          </div>
        ))}
        {error && <p role="alert">{error}</p>}
        <button disabled={busy} onClick={portal.logout}>Sign out without accepting</button>
      </section>
    </main>
  )
}
