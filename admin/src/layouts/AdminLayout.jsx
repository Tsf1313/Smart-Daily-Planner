import { useEffect, useRef, useState } from 'react'
import { Link, NavLink, Outlet, useLocation, useNavigate } from 'react-router-dom'
import SmartPlanMark from '../components/SmartPlanMark.jsx'
import UiIcon from '../components/UiIcon.jsx'
import './AdminLayout.css'

const navigationItems = [
  { label: 'Overview', path: '/preview', icon: 'overview', end: true },
  { label: 'User Management', path: '/preview/users', icon: 'users' },
  { label: 'Facility Management', path: '/preview/facilities', icon: 'facilities' },
  { label: 'Action History', path: '/preview/actions', icon: 'history' },
]

const pageTitles = {
  '/preview': 'Overview',
  '/preview/users': 'User Management',
  '/preview/facilities': 'Facility Management',
  '/preview/actions': 'Action History',
}

function focusFirstNavigationLink() {
  document
    .querySelector('#admin-sidebar .admin-navigation__link')
    ?.focus()
}

function AdminLayout() {
  const [isSidebarOpen, setIsSidebarOpen] = useState(false)
  const menuButtonRef = useRef(null)
  const location = useLocation()
  const navigate = useNavigate()
  const pageTitle = pageTitles[location.pathname] ?? 'Overview'

  useEffect(() => {
    if (!isSidebarOpen) return undefined
    if (window.matchMedia('(max-width: 900px)').matches) {
      focusFirstNavigationLink()
    }

    function handleKeyDown(event) {
      if (event.key === 'Escape') {
        setIsSidebarOpen(false)
        menuButtonRef.current?.focus()
      }
    }

    document.addEventListener('keydown', handleKeyDown)
    return () => document.removeEventListener('keydown', handleKeyDown)
  }, [isSidebarOpen])

  function closeSidebar() {
    setIsSidebarOpen(false)
    if (window.matchMedia('(max-width: 900px)').matches) {
      menuButtonRef.current?.focus()
    }
  }

  return (
    <div className="admin-shell">
      {isSidebarOpen && (
        <button
          aria-label="Close navigation menu"
          className="admin-sidebar-backdrop"
          onClick={closeSidebar}
          type="button"
        />
      )}

      <aside
        aria-label="Super Admin sidebar"
        className={`admin-sidebar${isSidebarOpen ? ' admin-sidebar--open' : ''}`}
        id="admin-sidebar"
        onTransitionEnd={(event) => {
          if (
            event.propertyName === 'transform' &&
            isSidebarOpen &&
            window.matchMedia('(max-width: 900px)').matches
          ) {
            focusFirstNavigationLink()
          }
        }}
      >
        <div className="admin-sidebar__brand">
          <Link
            aria-label="SmartPlan Overview"
            className="admin-sidebar__brand-link"
            onClick={closeSidebar}
            to="/preview"
          >
            <SmartPlanMark className="admin-sidebar__mark" />
            <span className="admin-sidebar__brand-name">SmartPlan</span>
          </Link>
          <p className="admin-sidebar__portal-label">SUPER ADMIN PORTAL</p>
        </div>

        <nav aria-label="Main navigation" className="admin-navigation">
          <p className="admin-navigation__label">WORKSPACE</p>
          {navigationItems.map((item) => (
            <NavLink
              className={({ isActive }) =>
                `admin-navigation__link${isActive ? ' admin-navigation__link--active' : ''}`
              }
              end={item.end}
              key={item.path}
              onClick={closeSidebar}
              to={item.path}
            >
              <UiIcon name={item.icon} />
              <span>{item.label}</span>
            </NavLink>
          ))}
        </nav>

        <div className="admin-sidebar__account">
          <div className="admin-profile">
            <span className="admin-avatar admin-avatar--sidebar" aria-hidden="true">
              SA
            </span>
            <span className="admin-profile__details">
              <span className="admin-profile__name">Admin preview</span>
              <span className="admin-profile__role">Development only</span>
            </span>
          </div>
          <button
            className="admin-signout"
            onClick={() => {
              closeSidebar()
              navigate('/')
            }}
            type="button"
          >
            <UiIcon name="logout" />
            <span>Sign Out</span>
          </button>
        </div>
      </aside>

      <div className="admin-main">
        <header className="admin-topbar">
          <button
            aria-controls="admin-sidebar"
            aria-expanded={isSidebarOpen}
            aria-label={isSidebarOpen ? 'Close navigation menu' : 'Open navigation menu'}
            className="admin-menu-button"
            onClick={() => setIsSidebarOpen((open) => !open)}
            ref={menuButtonRef}
            type="button"
          >
            <UiIcon name={isSidebarOpen ? 'close' : 'menu'} />
          </button>
          <h1 className="admin-topbar__title">{pageTitle}</h1>
          <div className="admin-topbar__actions">
            <span className="preview-mode-badge">
              <span className="preview-mode-badge__dot" />
              UI Preview Mode
            </span>
            <span
              aria-label="Development preview administrator avatar"
              className="admin-avatar admin-avatar--topbar"
              role="img"
            >
              SA
            </span>
          </div>
        </header>

        <main className="admin-content">
          <Outlet />
        </main>
      </div>
    </div>
  )
}

export default AdminLayout
