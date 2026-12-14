import { useEffect, useState } from 'react'
import UiIcon from '../components/UiIcon.jsx'
import { MOCK_ACTION_TYPES } from '../services/mockActionHistoryData.js'
import { mockActionHistoryService } from '../services/mockActionHistoryService.js'
import './ActionHistoryPage.css'

const PAGE_SIZE = 20
const ACTION_PRESENTATION = {
  'Suspend Account': { icon: 'suspendAccount', tone: 'suspend' },
  'Reactivate Account': { icon: 'reactivateAccount', tone: 'reactivate' },
  'Add Facility': { icon: 'facilityAdd', tone: 'add' },
  'Edit Facility': { icon: 'facilityEdit', tone: 'edit' },
  'Deactivate Facility': { icon: 'facilityDeactivate', tone: 'deactivate' },
}

const malaysiaDateTime = new Intl.DateTimeFormat('en-MY', {
  day: '2-digit',
  month: 'short',
  year: 'numeric',
  hour: '2-digit',
  minute: '2-digit',
  timeZone: 'Asia/Kuala_Lumpur',
  timeZoneName: 'short',
})

function formatMalaysiaDateTime(timestamp) {
  const date = new Date(timestamp)
  return Number.isNaN(date.getTime()) ? '—' : malaysiaDateTime.format(date)
}

function ActionHistoryPage() {
  const [search, setSearch] = useState('')
  const [actionType, setActionType] = useState('all')
  const [page, setPage] = useState(1)
  const [retryVersion, setRetryVersion] = useState(0)
  const [result, setResult] = useState(null)
  const [requestError, setRequestError] = useState(null)

  const requestKey = JSON.stringify([search, actionType, page, retryVersion])
  const pageResult = result?.key === requestKey ? result.pageResult : null
  const currentError =
    requestError?.key === requestKey ? requestError.message : ''
  const isLoading = !pageResult && !currentError
  const totalPages = pageResult
    ? Math.max(1, Math.ceil(pageResult.total / PAGE_SIZE))
    : 0
  const firstRecord = pageResult?.total
    ? (pageResult.page - 1) * PAGE_SIZE + 1
    : 0
  const lastRecord = pageResult
    ? Math.min(pageResult.page * PAGE_SIZE, pageResult.total)
    : 0
  const hasActiveFilters = Boolean(search.trim()) || actionType !== 'all'

  useEffect(() => {
    let isCurrentRequest = true

    mockActionHistoryService
      .listActions({ search, actionType, page, pageSize: PAGE_SIZE })
      .then((pageResult) => {
        if (!isCurrentRequest) return
        setResult({ key: requestKey, pageResult })
        setRequestError(null)
        if (pageResult.page !== page) setPage(pageResult.page)
      })
      .catch(() => {
        if (isCurrentRequest) {
          setRequestError({
            key: requestKey,
            message: 'Unable to load mock administrative activity. Try again.',
          })
        }
      })

    return () => {
      isCurrentRequest = false
    }
  }, [actionType, page, requestKey, retryVersion, search])

  function clearFilters() {
    setSearch('')
    setActionType('all')
    setPage(1)
  }

  return (
    <div className="action-history-page">
      <header className="action-history-heading">
        <div>
          <h2>Administrative activity</h2>
          <p>Review administrative records created in this development preview.</p>
        </div>
        <span className="action-history-mock-indicator">
          <span aria-hidden="true" />
          MOCK DATA
        </span>
      </header>

      <div className="action-history-notice" role="note">
        Fictional sample activity is provided for UI preview only; these entries do
        not represent earlier operations or real audit records. Actions completed
        in this preview are also mock-only.
      </div>

      <section
        aria-label="Administrative activity records"
        className="action-history-card"
      >
        <div className="action-history-toolbar">
          <div className="action-history-toolbar__heading">
            <h3>Action History</h3>
            <span>
              {pageResult
                ? `${pageResult.total} ${pageResult.total === 1 ? 'record' : 'records'}`
                : 'Loading...'}
            </span>
          </div>
          <div className="action-history-filters">
            <div className="action-history-search">
              <label className="form-label" htmlFor="action-history-search">
                Search administrator or target
              </label>
              <div className="action-history-search__control">
                <UiIcon name="search" size={18} />
                <input
                  autoComplete="off"
                  className="form-input"
                  id="action-history-search"
                  onChange={(event) => {
                    setSearch(event.target.value)
                    setPage(1)
                  }}
                  placeholder="Name"
                  type="search"
                  value={search}
                />
              </div>
            </div>
            <div className="action-history-type-filter">
              <label className="form-label" htmlFor="action-history-type">
                Action type
              </label>
              <select
                className="form-input"
                id="action-history-type"
                onChange={(event) => {
                  setActionType(event.target.value)
                  setPage(1)
                }}
                value={actionType}
              >
                <option value="all">All Actions</option>
                {MOCK_ACTION_TYPES.map((type) => (
                  <option key={type} value={type}>
                    {type}
                  </option>
                ))}
              </select>
            </div>
          </div>
        </div>

        <div aria-busy={isLoading} className="action-history-content">
          {isLoading && (
            <div
              aria-live="polite"
              className="action-history-state"
              role="status"
            >
              <span
                aria-hidden="true"
                className="action-history-state__spinner"
              />
              <h3>Loading administrative activity...</h3>
              <p>Loading mock action records.</p>
            </div>
          )}

          {!isLoading && currentError && (
            <div
              className="action-history-state action-history-state--error"
              role="alert"
            >
              <span aria-hidden="true" className="action-history-state__symbol">
                !
              </span>
              <h3>Could not load action history</h3>
              <p>{currentError}</p>
              <button
                className="action-history-secondary-button"
                onClick={() => setRetryVersion((version) => version + 1)}
                type="button"
              >
                Retry
              </button>
            </div>
          )}

          {!isLoading && !currentError && pageResult?.total === 0 && (
            <div className="action-history-state">
              <span aria-hidden="true" className="action-history-state__symbol">
                <UiIcon
                  name={hasActiveFilters ? 'search' : 'history'}
                  size={24}
                />
              </span>
              <h3>
                {hasActiveFilters
                  ? 'No activity found'
                  : 'No administrative activity yet'}
              </h3>
              <p>
                {hasActiveFilters
                  ? 'Try another administrator or target name, or clear the current filters.'
                  : 'There are no mock action records to display.'}
              </p>
              {hasActiveFilters && (
                <button
                  className="action-history-secondary-button"
                  onClick={clearFilters}
                  type="button"
                >
                  Clear filters
                </button>
              )}
            </div>
          )}

          {!isLoading && !currentError && pageResult?.items.length > 0 && (
            <div
              aria-label="Scrollable action history table"
              className="action-history-table-scroll"
              role="region"
              tabIndex={0}
            >
              <table className="action-history-table">
                <caption className="visually-hidden">
                  Mock administrative action history, newest first
                </caption>
                <thead>
                  <tr>
                    <th scope="col">Date &amp; Time (Malaysia)</th>
                    <th scope="col">Administrator</th>
                    <th scope="col">Action</th>
                    <th scope="col">Target Type</th>
                    <th scope="col">Target</th>
                  </tr>
                </thead>
                <tbody>
                  {pageResult.items.map((record) => {
                    const presentation =
                      ACTION_PRESENTATION[record.actionType] ??
                      ACTION_PRESENTATION['Edit Facility']

                    return (
                      <tr key={record.id}>
                        <td className="action-history-date">
                          <time dateTime={record.createdAt} title={record.createdAt}>
                            {formatMalaysiaDateTime(record.createdAt)}
                          </time>
                        </td>
                        <td>
                          <div className="action-history-admin">
                            <span aria-hidden="true">
                              <UiIcon name="shield" size={17} />
                            </span>
                            {record.actingAdminName}
                          </div>
                        </td>
                        <td>
                          <span
                            className={`action-history-action action-history-action--${presentation.tone}`}
                          >
                            <UiIcon name={presentation.icon} size={17} />
                            {record.actionType}
                          </span>
                        </td>
                        <td>
                          <span
                            className={`action-history-target-type action-history-target-type--${record.targetType.toLowerCase()}`}
                          >
                            {record.targetType}
                          </span>
                        </td>
                        <td className="action-history-target">
                          {record.targetName}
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
          <div className="action-history-pagination">
            <p>
              Showing {firstRecord}-{lastRecord} of {pageResult.total}{' '}
              {pageResult.total === 1 ? 'record' : 'records'}
            </p>
            <div
              aria-label="Action history pagination"
              className="action-history-pagination__controls"
            >
              <button
                aria-label="Previous page"
                className="action-history-pagination__button"
                disabled={pageResult.page <= 1}
                onClick={() => setPage((currentPage) => currentPage - 1)}
                type="button"
              >
                <UiIcon name="chevronLeft" size={18} />
              </button>
              <span aria-current="page">
                Page {pageResult.page} of {totalPages}
              </span>
              <button
                aria-label="Next page"
                className="action-history-pagination__button"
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
    </div>
  )
}

export default ActionHistoryPage
