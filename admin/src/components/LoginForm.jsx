import { useState } from 'react'

function validateCredentials(email, password) {
  const errors = {}
  const normalizedEmail = email.trim()

  if (!normalizedEmail) {
    errors.email = 'Email address is required.'
  } else if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizedEmail)) {
    errors.email = 'Enter a valid email address.'
  }

  if (!password) {
    errors.password = 'Password is required.'
  }

  return errors
}

function EyeIcon({ hidden }) {
  return hidden ? (
    <svg viewBox="0 0 24 24" fill="none" aria-hidden="true">
      <path d="M3 3l18 18M10.6 10.6a2 2 0 0 0 2.8 2.8" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round"/>
      <path d="M9.9 5.2A10.7 10.7 0 0 1 12 5c5.2 0 8.5 4.7 9.5 6.4a1.2 1.2 0 0 1 0 1.2 16.4 16.4 0 0 1-3.1 3.8M6.2 6.3a16.7 16.7 0 0 0-3.7 5.1 1.2 1.2 0 0 0 0 1.2C3.5 14.3 6.8 19 12 19c.9 0 1.8-.2 2.6-.5" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round"/>
    </svg>
  ) : (
    <svg viewBox="0 0 24 24" fill="none" aria-hidden="true">
      <path d="M2.5 12s3.2-6 9.5-6 9.5 6 9.5 6-3.2 6-9.5 6-9.5-6-9.5-6Z" stroke="currentColor" strokeWidth="1.8" strokeLinejoin="round"/>
      <circle cx="12" cy="12" r="2.5" stroke="currentColor" strokeWidth="1.8"/>
    </svg>
  )
}

function LoginForm({ login }) {
  const [errors, setErrors] = useState({})
  const [isPasswordVisible, setIsPasswordVisible] = useState(false)
  const [statusMessage, setStatusMessage] = useState('')

  function handleChange(field) {
    setErrors((currentErrors) => {
      if (!currentErrors[field]) return currentErrors
      const nextErrors = { ...currentErrors }
      delete nextErrors[field]
      return nextErrors
    })
    setStatusMessage('')
  }

  const [busy, setBusy] = useState(false)
  async function handleSubmit(event) {
    event.preventDefault()
    const formData = new FormData(event.currentTarget)
    const email = String(formData.get('email') ?? '')
    const password = String(formData.get('password') ?? '')
    const validationErrors = validateCredentials(email, password)

    setErrors(validationErrors)
    setStatusMessage('')

    if (Object.keys(validationErrors).length > 0) return

    if (busy) return
    setIsPasswordVisible(false)
    setBusy(true)
    try {
      await login(email.trim(), password)
    } catch (error) {
      setStatusMessage(error.message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <form className="login-form" onSubmit={handleSubmit} noValidate>
      <div className="form-field">
        <label className="form-label" htmlFor="admin-email">Email address</label>
        <input
          autoComplete="username"
          className="form-input"
          disabled={busy}
          id="admin-email"
          name="email"
          onChange={() => handleChange('email')}
          placeholder="name@university.edu"
          type="email"
          aria-describedby={errors.email ? 'email-error' : undefined}
          aria-invalid={Boolean(errors.email)}
        />
        {errors.email && (
          <p className="form-field__error" id="email-error" role="alert">
            {errors.email}
          </p>
        )}
      </div>

      <div className="form-field">
        <label className="form-label" htmlFor="admin-password">Password</label>
        <div className="form-control-wrap">
          <input
            autoComplete="current-password"
            className="form-input form-input--with-action"
            disabled={busy}
            id="admin-password"
            name="password"
            onChange={() => handleChange('password')}
            placeholder="Enter your password"
            type={isPasswordVisible ? 'text' : 'password'}
            aria-describedby={errors.password ? 'password-error' : undefined}
            aria-invalid={Boolean(errors.password)}
          />
          <button
            aria-label={isPasswordVisible ? 'Hide password' : 'Show password'}
            aria-pressed={isPasswordVisible}
            className="form-password-toggle"
            onClick={() => setIsPasswordVisible((visible) => !visible)}
            type="button"
          >
            <EyeIcon hidden={!isPasswordVisible} />
          </button>
        </div>
        {errors.password && (
          <p className="form-field__error" id="password-error" role="alert">
            {errors.password}
          </p>
        )}
      </div>

      <button className="button-primary" type="submit" disabled={busy}>
        {busy ? 'Signing in…' : 'Sign In'}
        <svg viewBox="0 0 20 20" fill="none" aria-hidden="true">
          <path d="M4 10h12m-5-5 5 5-5 5" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round"/>
        </svg>
      </button>

      {statusMessage && (
        <p className="form-status" role="alert">
          {statusMessage}
        </p>
      )}
    </form>
  )
}

export default LoginForm
