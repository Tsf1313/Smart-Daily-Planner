import { Link } from 'react-router-dom'
import UiIcon from '../components/UiIcon.jsx'
import './OverviewPage.css'

const quickActions = [
  {
    title: 'Manage Users',
    description: 'Open the user management preview',
    path: '/preview/users',
    icon: 'users',
    tone: 'violet',
  },
  {
    title: 'Manage Facilities',
    description: 'Open the facility management preview',
    path: '/preview/facilities',
    icon: 'facilities',
    tone: 'mint',
  },
  {
    title: 'View Action History',
    description: 'Open the action history preview',
    path: '/preview/actions',
    icon: 'history',
    tone: 'amber',
  },
]

const systemStatuses = [
  { title: 'Firebase Authentication', icon: 'shield' },
  { title: 'Backend API', icon: 'server' },
]

function OverviewPage() {
  return (
    <div className="overview-page">
      <section aria-labelledby="welcome-heading" className="welcome-banner">
        <div className="welcome-banner__copy">
          <p className="welcome-banner__eyebrow">OVERVIEW</p>
          <h2 id="welcome-heading">Welcome, Super Admin!</h2>
          <p>
            Your administration workspace preview. Connect authentication and
            the backend before managing SmartPlan.
          </p>
        </div>
        <div aria-hidden="true" className="welcome-banner__art">
          <span className="welcome-banner__art-ring welcome-banner__art-ring--outer" />
          <span className="welcome-banner__art-ring welcome-banner__art-ring--inner" />
          <span className="welcome-banner__art-icon">
            <UiIcon name="overview" size={34} />
          </span>
          <span className="welcome-banner__art-spark" />
        </div>
      </section>

      <section aria-labelledby="quick-actions-heading" className="overview-section">
        <div className="overview-section__heading">
          <div>
            <h2 id="quick-actions-heading">Quick Actions</h2>
            <p>Explore the management areas available in this preview.</p>
          </div>
        </div>
        <div className="quick-action-grid">
          {quickActions.map((action) => (
            <Link
              className="quick-action-card"
              key={action.path}
              to={action.path}
            >
              <span className={`quick-action-card__icon quick-action-card__icon--${action.tone}`}>
                <UiIcon name={action.icon} size={22} />
              </span>
              <span className="quick-action-card__text">
                <span className="quick-action-card__title">{action.title}</span>
                <span className="quick-action-card__description">
                  {action.description}
                </span>
              </span>
              <span aria-hidden="true" className="quick-action-card__arrow">
                <UiIcon name="arrow" size={18} />
              </span>
            </Link>
          ))}
        </div>
      </section>

      <section aria-labelledby="system-status-heading" className="system-status-card">
        <div className="system-status-card__heading">
          <div>
            <h2 id="system-status-heading">System Status</h2>
            <p>Connections are not configured in this development preview.</p>
          </div>
          <span className="system-status-card__preview">PREVIEW</span>
        </div>
        <ul className="system-status-list">
          {systemStatuses.map((status) => (
            <li className="system-status-item" key={status.title}>
              <span className="system-status-item__service">
                <span className="system-status-item__icon">
                  <UiIcon name={status.icon} size={18} />
                </span>
                <span>{status.title}</span>
              </span>
              <span className="system-status-item__state">
                <span className="system-status-item__dot" />
                Not connected
              </span>
            </li>
          ))}
        </ul>
      </section>
    </div>
  )
}

export default OverviewPage
