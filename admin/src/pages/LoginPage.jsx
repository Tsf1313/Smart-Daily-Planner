import BrandPanel from '../components/BrandPanel.jsx'
import LoginForm from '../components/LoginForm.jsx'
import './LoginPage.css'

function LoginPage() {
  return (
    <main className="login-layout">
      <BrandPanel />

      <section className="login-panel" aria-labelledby="login-heading">
        <div className="login-card">
          <div className="login-card__header">
            <p className="login-kicker">
              <span className="login-kicker__icon" aria-hidden="true">
                <svg viewBox="0 0 20 20" fill="none">
                  <path d="M10 2.5 16 5v4.3c0 3.8-2.4 6.9-6 8.2-3.6-1.3-6-4.4-6-8.2V5l6-2.5Z" stroke="currentColor" strokeWidth="1.5" strokeLinejoin="round"/>
                  <path d="m7.5 9.8 1.7 1.7 3.5-3.7" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round"/>
                </svg>
              </span>
              SUPER ADMIN
            </p>
            <h2 className="login-title" id="login-heading">Welcome Back</h2>
            <p className="login-subtitle">
              Sign in to your administration account
            </p>
          </div>

          <div className="connection-notice" role="note">
            <span className="connection-notice__indicator" aria-hidden="true" />
            Authentication not connected
          </div>

          <LoginForm />

          <div className="login-card__footer">
            <span className="footer-lock" aria-hidden="true">
              <svg viewBox="0 0 18 18" fill="none">
                <rect x="3.5" y="8" width="11" height="8" rx="2" stroke="currentColor" strokeWidth="1.4"/>
                <path d="M6 8V5.5a3 3 0 0 1 6 0V8" stroke="currentColor" strokeWidth="1.4" strokeLinecap="round"/>
              </svg>
            </span>
            Authorized administrators only
          </div>
        </div>
        {import.meta.env.DEV && (
          <a className="login-preview-option" href="/preview">
            <span>Preview Dashboard</span>
            <span className="login-preview-option__label">Development only</span>
          </a>
        )}
        <p className="login-panel__copyright">SmartPlan · Super Admin Portal</p>
      </section>
    </main>
  )
}

export default LoginPage
