import { useEffect, useState } from 'react'
import ConfirmationDialog from '../components/ConfirmationDialog.jsx'
import UiIcon from '../components/UiIcon.jsx'
import {
  CURRENT_PREVIEW_ADMIN_ID,
} from '../services/mockUsers.js'
import { mockUserService } from '../services/mockUserService.js'
import './UserManagementPage.css'

const PAGE_SIZE = 20
const ROLE_LABELS = {
  student: 'Student',
  super_admin: 'Super Admin',
}
const STATUS_LABELS = {
  active: 'Active',
  suspended: 'Suspended',
}

function getInitials(name) {
  return name
    .split(/\s+/)
    .slice(0, 2)
    .map((part) => part[0])
    .join('')
    .toUpperCase()
}

function formatCreatedDate(createdAt) {
  const date = new Date(createdAt)
  if (Number.isNaN(date.getTime())) return '—'

  return new Intl.DateTimeFormat('en-MY', {
    day: '2-digit',
    month: 'short',
    year: 'numeric',
    timeZone: 'Asia/Kuala_Lumpur',
  }).format(date)
}

function UserManagementPage() {
  const [search, setSearch] = useState('')
  const [statusFilter, setStatusFilter] = useState('all')
  const [page, setPage] = useState(1)
  const [refreshVersion, setRefreshVersion] = useState(0)
  const [retryVersion, setRetryVersion] = useState(0)
  const [result, setResult] = useState(null)
  const [requestError, setRequestError] = useState(null)
  const [selectedAction, setSelectedAction] = useState(null)
  const [isUpdating, setIsUpdating] = useState(false)
  const [actionError, setActionError] = useState('')
  const [notification, setNotification] = useState('')

  const requestKey = JSON.stringify([
    search,
    statusFilter,
    page,
    refreshVersion,
    retryVersion,
  ])
  const pageResult = result?.key === requestKey ? result.pageResult : null
  const summary = result?.key === requestKey ? result.summary : null
  const currentError = requestError?.key === requestKey ? requestError.message : ''
  const isLoading = !pageResult && !currentError
  const totalPages = pageResult ? Math.ceil(pageResult.total / PAGE_SIZE) : 0
  const firstRecord = pageResult?.total
    ? (pageResult.page - 1) * PAGE_SIZE + 1
    : 0
  const lastRecord = pageResult
    ? Math.min(pageResult.page * PAGE_SIZE, pageResult.total)
    : 0
  const hasActiveFilters = Boolean(search.trim()) || statusFilter !== 'all'
  const actionUser = selectedAction?.user
  const nextStatus = selectedAction?.nextStatus ?? 'suspended'
  const actionLabel = nextStatus === 'suspended' ? 'Suspend' : 'Reactivate'

  useEffect(() => {
    let isCurrentRequest = true

    Promise.all([
      mockUserService.listUsers({
        search,
        status: statusFilter,
        page,
        pageSize: PAGE_SIZE,
      }),
      mockUserService.getSummary(),
    ])
      .then(([nextPageResult, nextSummary]) => {
        if (!isCurrentRequest) return
        setResult({
          key: requestKey,
          pageResult: nextPageResult,
          summary: nextSummary,
        })
        setRequestError(null)
        if (nextPageResult.page !== page) setPage(nextPageResult.page)
      })
      .catch(() => {
        if (isCurrentRequest) {
          setRequestError({
            key: requestKey,
            message: 'Unable to load mock user accounts. Try again.',
          })
        }
      })

    return () => {
      isCurrentRequest = false
    }
  }, [page, refreshVersion, requestKey, retryVersion, search, statusFilter])

  function openStatusConfirmation(user) {
    if (user.id === CURRENT_PREVIEW_ADMIN_ID || isUpdating) return
    setActionError('')
    setSelectedAction({
      user,
      nextStatus: user.status === 'active' ? 'suspended' : 'active',
    })
  }

  async function confirmStatusChange() {
    if (!actionUser || isUpdating) return
    if (actionUser.id === CURRENT_PREVIEW_ADMIN_ID) {
      setActionError('The current preview administrator account cannot be changed.')
      return
    }

    setIsUpdating(true)
    setActionError('')
    try {
      await mockUserService.changeUserStatus(actionUser.id, nextStatus)
      setNotification(
        `Mock update only: ${actionUser.name} is now ${STATUS_LABELS[nextStatus]}.`,
      )
      setSelectedAction(null)
      setRefreshVersion((version) => version + 1)
    } catch {
      setActionError('The mock status change could not be completed. Try again.')
    } finally {
      setIsUpdating(false)
    }
  }

  function clearFilters() {
    setSearch('')
    setStatusFilter('all')
    setPage(1)
  }

  return (
    <div className="user-management-page">
      <header className="users-page-heading">
        <div>
          <h2>Manage user accounts</h2>
          <p>Search and manage SmartPlan user accounts.</p>
        </div>
        <span className="mock-data-indicator">
          <span className="mock-data-indicator__dot" />
          MOCK DATA
        </span>
      </header>

      <div className="mock-data-notice">
        These fictional example.com accounts are for preview only. Changes stay
        in mock data and are not sent to the backend.
      </div>

      <section aria-label="Mock account summary" className="user-summary-grid">
        <article className="user-summary-card">
          <span className="user-summary-card__icon user-summary-card__icon--total">
            <UiIcon name="users" size={20} />
          </span>
          <span className="user-summary-card__details">
            <span className="user-summary-card__label">Total Users</span>
            <strong>{summary?.totalUsers ?? '—'}</strong>
          </span>
        </article>
        <article className="user-summary-card">
          <span className="user-summary-card__icon user-summary-card__icon--active">
            <UiIcon name="shield" size={20} />
          </span>
          <span className="user-summary-card__details">
            <span className="user-summary-card__label">Active Users</span>
            <strong>{summary?.activeUsers ?? '—'}</strong>
          </span>
        </article>
        <article className="user-summary-card">
          <span className="user-summary-card__icon user-summary-card__icon--suspended">
            <UiIcon name="history" size={20} />
          </span>
          <span className="user-summary-card__details">
            <span className="user-summary-card__label">Suspended Users</span>
            <strong>{summary?.suspendedUsers ?? '—'}</strong>
          </span>
        </article>
      </section>

      <section aria-label="User account results" className="user-list-card">
        <div className="user-list-toolbar">
          <div className="user-list-toolbar__heading">
            <h3>Accounts</h3>
            <span>{pageResult ? `${pageResult.total} total` : 'Loading...'}</span>
          </div>
          <div className="user-list-filters">
            <div className="user-search-field">
              <label className="form-label" htmlFor="user-search">
                Search users
              </label>
              <div className="user-search-field__control">
                <UiIcon name="search" size={18} />
                <input
                  autoComplete="off"
                  className="form-input"
                  id="user-search"
                  onChange={(event) => {
                    setSearch(event.target.value)
                    setPage(1)
                  }}
                  placeholder="Name or email"
                  type="search"
                  value={search}
                />
              </div>
            </div>
            <div className="user-status-field">
              <label className="form-label" htmlFor="user-status">
                Status
              </label>
              <select
                className="form-input"
                id="user-status"
                onChange={(event) => {
                  setStatusFilter(event.target.value)
                  setPage(1)
                }}
                value={statusFilter}
              >
                <option value="all">All Statuses</option>
                <option value="active">Active</option>
                <option value="suspended">Suspended</option>
              </select>
            </div>
          </div>
        </div>

        <div aria-busy={isLoading} className="user-list-content">
          {isLoading && (
            <div className="user-list-state" role="status" aria-live="polite">
              <span className="user-list-state__spinner" aria-hidden="true" />
              <h3>Loading user accounts...</h3>
              <p>Loading mock account records.</p>
            </div>
          )}

          {!isLoading && currentError && (
            <div className="user-list-state user-list-state--error" role="alert">
              <span className="user-list-state__symbol" aria-hidden="true">!</span>
              <h3>Could not load accounts</h3>
              <p>{currentError}</p>
              <button
                className="user-secondary-button"
                onClick={() => setRetryVersion((version) => version + 1)}
                type="button"
              >
                Retry
              </button>
            </div>
          )}

          {!isLoading && !currentError && pageResult?.total === 0 && (
            <div className="user-list-state">
              <span className="user-list-state__symbol" aria-hidden="true">
                <UiIcon name={hasActiveFilters ? 'search' : 'users'} size={24} />
              </span>
              <h3>{hasActiveFilters ? 'No users found' : 'No user accounts yet'}</h3>
              <p>
                {hasActiveFilters
                  ? 'Try another name or email, or clear the current filters.'
                  : 'There are no mock account records to display.'}
              </p>
              {hasActiveFilters && (
                <button className="user-secondary-button" onClick={clearFilters} type="button">
                  Clear filters
                </button>
              )}
            </div>
          )}

          {!isLoading && !currentError && pageResult?.items.length > 0 && (
            <div
              aria-label="Scrollable user table"
              className="user-table-scroll"
              role="region"
              tabIndex={0}
            >
              <table className="user-table">
                <caption className="visually-hidden">
                  Mock SmartPlan user accounts
                </caption>
                <thead>
                  <tr>
                    <th scope="col">Name</th>
                    <th scope="col">Email</th>
                    <th scope="col">Role</th>
                    <th scope="col">Status</th>
                    <th scope="col">Created Date</th>
                    <th scope="col">Actions</th>
                  </tr>
                </thead>
                <tbody>
                  {pageResult.items.map((user) => {
                    const isOwnAccount = user.id === CURRENT_PREVIEW_ADMIN_ID
                    const targetStatus =
                      user.status === 'active' ? 'suspended' : 'active'
                    const actionText =
                      targetStatus === 'suspended' ? 'Suspend' : 'Reactivate'

                    return (
                      <tr key={user.id}>
                        <td>
                          <div className="user-name-cell">
                            <span className="user-name-cell__avatar" aria-hidden="true">
                              {getInitials(user.name)}
                            </span>
                            <span className="user-name-cell__name">{user.name}</span>
                          </div>
                        </td>
                        <td className="user-email-cell">{user.email}</td>
                        <td>
                          <span className="user-role-label">
                            {ROLE_LABELS[user.role] ?? user.role}
                          </span>
                        </td>
                        <td>
                          <span
                            className={`user-status-badge user-status-badge--${user.status}`}
                          >
                            <span />
                            {STATUS_LABELS[user.status] ?? user.status}
                          </span>
                        </td>
                        <td className="user-created-date">
                          {formatCreatedDate(user.createdAt)}
                        </td>
                        <td>
                          <div className="user-action-cell">
                            <button
                              aria-describedby={
                                isOwnAccount ? 'current-admin-action-hint' : undefined
                              }
                              aria-label={`${actionText} ${user.name}`}
                              className={`user-action-button user-action-button--${targetStatus}`}
                              disabled={isOwnAccount || isUpdating}
                              onClick={() => openStatusConfirmation(user)}
                              title={
                                isOwnAccount
                                  ? 'The current preview administrator account cannot be changed.'
                                  : undefined
                              }
                              type="button"
                            >
                              {isUpdating ? 'Updating...' : actionText}
                            </button>
                            {isOwnAccount && (
                              <span
                                className="user-action-cell__hint"
                                id="current-admin-action-hint"
                              >
                                Current preview admin
                              </span>
                            )}
                          </div>
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>
          )}
        </div>

        {!isLoading && !currentError && pageResult?.total > 0 && (
          <div className="user-pagination">
            <p>
              Showing {firstRecord}-{lastRecord} of {pageResult.total} accounts
            </p>
            <div aria-label="User table pagination" className="user-pagination__controls">
              <button
                aria-label="Previous page"
                className="user-pagination__button"
                disabled={pageResult.page <= 1}
                onClick={() => setPage((currentPage) => currentPage - 1)}
                type="button"
              >
                <UiIcon name="chevronLeft" size={18} />
              </button>
              <span aria-current="page" className="user-pagination__current">
                Page {pageResult.page} of {totalPages}
              </span>
              <button
                aria-label="Next page"
                className="user-pagination__button"
                disabled={pageResult.page >= totalPages}
                onClick={() => setPage((currentPage) => currentPage + 1)}
                type="button"
              >
                <UiIcon name="chevronRight" size={18} />
              </button>
            </div>
          </div>
        )}
      </section>

      {notification && (
        <div aria-live="polite" className="user-mock-notification" role="status">
          <span className="user-mock-notification__marker" aria-hidden="true">✓</span>
          <p>{notification}</p>
          <button
            aria-label="Dismiss mock status notification"
            onClick={() => setNotification('')}
            type="button"
          >
            ×
          </button>
        </div>
      )}

      <ConfirmationDialog
        confirmLabel={`Confirm ${actionLabel.toLowerCase()}`}
        description={
          actionUser
            ? `Are you sure you want to ${actionLabel.toLowerCase()} ${actionUser.name}? This only changes local mock data in the development preview.`
            : ''
        }
        errorMessage={actionError}
        isBusy={isUpdating}
        onCancel={() => {
          setSelectedAction(null)
          setActionError('')
        }}
        onConfirm={confirmStatusChange}
        open={Boolean(selectedAction)}
        title={`${actionLabel} account?`}
      />
    </div>
  )
}

export default UserManagementPage
