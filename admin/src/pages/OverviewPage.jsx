import { useState, useEffect } from 'react'
import { Link, useOutletContext } from 'react-router-dom'
import UiIcon from '../components/UiIcon.jsx'
import './OverviewPage.css'

const quickActions = [
  {
    title: 'Manage Users',
    description: 'Open the user management',
    path: '/admin/users',
    icon: 'users',
    tone: 'violet',
  },
  {
    title: 'Manage Facilities',
    description: 'Open the facility management',
    path: '/admin/facilities',
    icon: 'facilities',
    tone: 'mint',
  },
  {
    title: 'View Action History',
    description: 'Open the action history',
    path: '/admin/actions',
    icon: 'history',
    tone: 'amber',
  },
]

function OverviewPage() {
  const { statistics } = useOutletContext()
  const [data, setData] = useState(null)
  const [version, setVersion] = useState(0)
  useEffect(() => {
    let active = true
    statistics().then(value => { if (active) setData(value) })
      .catch(() => { if (active) setData(false) })
    return () => { active = false }
  }, [statistics, version])
  const metrics = data ? [
    ['Active students', data.users.active, 'users'],
    ['Suspended students', data.users.suspended, 'users'],
    ['Active facilities', data.facilities.active, 'facilities'],
    ['Saved routines', data.tasks.routines, 'overview'],
    ['Saved deadlines', data.tasks.deadlines, 'overview'],
    ['Completed today', data.tasks.today.completed, 'overview'],
    ['Pending today', data.tasks.today.pending, 'overview'],
  ] : []
  return (
    <div className="overview-page">
      <section aria-labelledby="welcome-heading" className="welcome-banner">
        <div className="welcome-banner__copy">
          <p className="welcome-banner__eyebrow">OVERVIEW</p>
          <h2 id="welcome-heading">Welcome, Super Admin!</h2>
          <p>
            Manage student access and campus locations for SmartPlan.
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
            <p>Manage access and locations or review recent changes.</p>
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
            <h2 id="system-status-heading">Planner statistics</h2>
            <p>Today follows Malaysia time. Pending counts exclude overdue work.</p>
          </div>
          <button className="statistics-refresh" disabled={data === null} type="button" onClick={() => { setData(null); setVersion(v => v + 1) }}>{data === null ? 'Refreshing…' : 'Refresh'}</button>
        </div>
        {data === null && <div role="status" aria-label="Loading statistics" className="statistics-loading">
          {[0, 1, 2].map(row => <span key={row} />)}
        </div>}
        {data === false && <p role="alert">Statistics unavailable. Try refreshing.</p>}
        <ul className="system-status-list">
          {metrics.map(([title, value, icon]) => (
            <li className="system-status-item" key={title}>
              <span className="system-status-item__service">
                <span className="system-status-item__icon">
                  <UiIcon name={icon} size={18} />
                </span>
                <span>{title}</span>
              </span>
              <span className="system-status-item__state">
                {value}
              </span>
            </li>
          ))}
        </ul>
      </section>
    </div>
  )
}

export default OverviewPage
