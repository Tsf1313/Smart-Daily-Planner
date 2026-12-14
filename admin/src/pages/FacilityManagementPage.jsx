import { useEffect, useState } from 'react'
import ConfirmationDialog from '../components/ConfirmationDialog.jsx'
import FacilityFormDialog from '../components/FacilityFormDialog.jsx'
import UiIcon from '../components/UiIcon.jsx'
import { mockFacilityService } from '../services/mockFacilityService.js'
import './FacilityManagementPage.css'

const PAGE_SIZE = 20

function FacilityManagementPage() {
  const [search, setSearch] = useState('')
  const [statusFilter, setStatusFilter] = useState('all')
  const [page, setPage] = useState(1)
  const [refreshVersion, setRefreshVersion] = useState(0)
  const [retryVersion, setRetryVersion] = useState(0)
  const [result, setResult] = useState(null)
  const [requestError, setRequestError] = useState(null)
  const [formState, setFormState] = useState(null)
  const [formInstance, setFormInstance] = useState(0)
  const [selectedFacility, setSelectedFacility] = useState(null)
  const [isDeactivating, setIsDeactivating] = useState(false)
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

  useEffect(() => {
    let isCurrentRequest = true

    Promise.all([
      mockFacilityService.listFacilities({
        search,
        status: statusFilter,
        page,
        pageSize: PAGE_SIZE,
      }),
      mockFacilityService.getSummary(),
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
            message: 'Unable to load mock facilities. Try again.',
          })
        }
      })

    return () => {
      isCurrentRequest = false
    }
  }, [page, refreshVersion, requestKey, retryVersion, search, statusFilter])

  async function saveFacility(values) {
    if (formState?.mode === 'edit' && formState.facility) {
      const hasChanges =
        formState.facility.name !== values.name ||
        formState.facility.latitude !== values.latitude ||
        formState.facility.longitude !== values.longitude
      const updatedFacility = await mockFacilityService.updateFacility(
        formState.facility.facilityId,
        values,
      )
      setNotification(
        hasChanges
          ? `Mock data only: ${updatedFacility.name} was updated.`
          : `No changes were made to ${updatedFacility.name}.`,
      )
      if (hasChanges) setRefreshVersion((version) => version + 1)
    } else {
      const addedFacility = await mockFacilityService.createFacility(values)
      setNotification(`Mock data only: ${addedFacility.name} was added.`)
      setSearch('')
      setStatusFilter('all')
      setPage(1)
      setRefreshVersion((version) => version + 1)
    }

    setFormState(null)
  }

  async function confirmDeactivation() {
    if (!selectedFacility || isDeactivating) return

    setIsDeactivating(true)
    setActionError('')
    try {
      const deactivatedFacility = await mockFacilityService.deactivateFacility(
        selectedFacility.facilityId,
      )
      setNotification(
        `Mock data only: ${deactivatedFacility.name} is now inactive.`,
      )
      setSelectedFacility(null)
      setRefreshVersion((version) => version + 1)
    } catch {
      setActionError('The mock facility could not be deactivated. Try again.')
    } finally {
      setIsDeactivating(false)
    }
  }

  function clearFilters() {
    setSearch('')
    setStatusFilter('all')
    setPage(1)
  }

  return (
    <div className="facility-management-page">
      <header className="facility-page-heading">
        <div>
          <h2>Manage campus locations</h2>
          <p>
            Maintain the campus locations shown in SmartPlan&apos;s mobile location
            picker.
          </p>
        </div>
        <div className="facility-page-heading__actions">
          <span className="facility-mock-indicator">
            <span className="facility-mock-indicator__dot" />
            MOCK DATA
          </span>
          <button
            className="facility-add-button"
            onClick={() => {
              setNotification('')
              setFormInstance((instance) => instance + 1)
              setFormState({ mode: 'add', facility: null })
            }}
            type="button"
          >
            <span aria-hidden="true">+</span>
            Add Facility
          </button>
        </div>
      </header>

      <div className="facility-mock-notice">
        All sample facility names and coordinates are illustrative and unverified.
        They are not confirmed campus locations, and changes stay in mock data.
      </div>

      <section aria-label="Facility summary" className="facility-summary-grid">
        <article className="facility-summary-card">
          <span className="facility-summary-card__icon facility-summary-card__icon--total">
            <UiIcon name="facilities" size={20} />
          </span>
          <span className="facility-summary-card__details">
            <span className="facility-summary-card__label">Total Facilities</span>
            <strong>{summary?.totalFacilities ?? '—'}</strong>
          </span>
        </article>
        <article className="facility-summary-card">
          <span className="facility-summary-card__icon facility-summary-card__icon--active">
            <UiIcon name="shield" size={20} />
          </span>
          <span className="facility-summary-card__details">
            <span className="facility-summary-card__label">Active Facilities</span>
            <strong>{summary?.activeFacilities ?? '—'}</strong>
          </span>
        </article>
        <article className="facility-summary-card">
          <span className="facility-summary-card__icon facility-summary-card__icon--inactive">
            <UiIcon name="history" size={20} />
          </span>
          <span className="facility-summary-card__details">
            <span className="facility-summary-card__label">Inactive Facilities</span>
            <strong>{summary?.inactiveFacilities ?? '—'}</strong>
          </span>
        </article>
      </section>

      <section aria-label="Facility results" className="facility-list-card">
        <div className="facility-list-toolbar">
          <div className="facility-list-toolbar__heading">
            <h3>Facilities</h3>
            <span>
              {pageResult ? `${pageResult.total} total` : 'Loading...'}
            </span>
          </div>
          <div className="facility-list-filters">
            <div className="facility-search-field">
              <label className="form-label" htmlFor="facility-search">
                Search facilities
              </label>
              <div className="facility-search-field__control">
                <UiIcon name="search" size={18} />
                <input
                  autoComplete="off"
                  className="form-input"
                  id="facility-search"
                  onChange={(event) => {
                    setSearch(event.target.value)
                    setPage(1)
                  }}
                  placeholder="Facility name"
                  type="search"
                  value={search}
                />
              </div>
            </div>
            <div className="facility-status-field">
              <label className="form-label" htmlFor="facility-status-filter">
                Status
              </label>
              <select
                className="form-input"
                id="facility-status-filter"
                onChange={(event) => {
                  setStatusFilter(event.target.value)
                  setPage(1)
                }}
                value={statusFilter}
              >
                <option value="all">All Statuses</option>
                <option value="active">Active</option>
                <option value="inactive">Inactive</option>
              </select>
            </div>
          </div>
        </div>

        <div aria-busy={isLoading} className="facility-list-content">
          {isLoading && (
            <div className="facility-list-state" role="status" aria-live="polite">
              <span className="facility-list-state__spinner" aria-hidden="true" />
              <h3>Loading facilities...</h3>
              <p>Loading illustrative mock facility records.</p>
            </div>
          )}

          {!isLoading && currentError && (
            <div className="facility-list-state facility-list-state--error" role="alert">
              <span className="facility-list-state__symbol" aria-hidden="true">!</span>
              <h3>Could not load facilities</h3>
              <p>{currentError}</p>
              <button
                className="facility-secondary-button"
                onClick={() => setRetryVersion((version) => version + 1)}
                type="button"
              >
                Retry
              </button>
            </div>
          )}

          {!isLoading && !currentError && pageResult?.total === 0 && (
            <div className="facility-list-state">
              <span className="facility-list-state__symbol" aria-hidden="true">
                <UiIcon name={hasActiveFilters ? 'search' : 'facilities'} size={24} />
              </span>
              <h3>
                {hasActiveFilters ? 'No facilities found' : 'No facilities yet'}
              </h3>
              <p>
                {hasActiveFilters
                  ? 'Try another facility name or clear the current filters.'
                  : 'There are no illustrative mock facility records to display.'}
              </p>
              {hasActiveFilters && (
                <button
                  className="facility-secondary-button"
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
              aria-label="Scrollable facility table"
              className="facility-table-scroll"
              role="region"
              tabIndex={0}
            >
              <table className="facility-table">
                <caption className="visually-hidden">
                  Illustrative mock campus facilities
                </caption>
                <thead>
                  <tr>
                    <th scope="col">Facility Name</th>
                    <th scope="col">Latitude</th>
                    <th scope="col">Longitude</th>
                    <th scope="col">Status</th>
                    <th scope="col">Actions</th>
                  </tr>
                </thead>
                <tbody>
                  {pageResult.items.map((facility) => (
                    <tr key={facility.facilityId}>
                      <td>
                        <div className="facility-name-cell">
                          <span
                            aria-hidden="true"
                            className="facility-name-cell__icon"
                          >
                            <UiIcon name="facilities" size={18} />
                          </span>
                          <span className="facility-name-cell__name">
                            {facility.name}
                          </span>
                        </div>
                      </td>
                      <td className="facility-coordinate">
                        {facility.latitude}
                      </td>
                      <td className="facility-coordinate">
                        {facility.longitude}
                      </td>
                      <td>
                        <span
                          className={`facility-status-badge facility-status-badge--${
                            facility.isActive ? 'active' : 'inactive'
                          }`}
                        >
                          <span aria-hidden="true" />
                          {facility.isActive ? 'Active' : 'Inactive'}
                        </span>
                      </td>
                      <td>
                        <div className="facility-action-cell">
                          <button
                            aria-label={`Edit ${facility.name}`}
                            className="facility-edit-button"
                            disabled={isDeactivating}
                            onClick={() => {
                              setNotification('')
                              setFormInstance((instance) => instance + 1)
                              setFormState({ mode: 'edit', facility })
                            }}
                            type="button"
                          >
                            Edit
                          </button>
                          {facility.isActive && (
                            <button
                              aria-label={`Deactivate ${facility.name}`}
                              className="facility-deactivate-button"
                              disabled={isDeactivating}
                              onClick={() => {
                                setActionError('')
                                setSelectedFacility(facility)
                              }}
                              type="button"
                            >
                              Deactivate
                            </button>
                          )}
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>

        {!isLoading && !currentError && pageResult?.total > 0 && (
          <div className="facility-pagination">
            <p>
              Showing {firstRecord}-{lastRecord} of {pageResult.total} facilities
            </p>
            <div
              aria-label="Facility table pagination"
              className="facility-pagination__controls"
            >
              <button
                aria-label="Previous page"
                className="facility-pagination__button"
                disabled={pageResult.page <= 1}
                onClick={() => setPage((currentPage) => currentPage - 1)}
                type="button"
              >
                <UiIcon name="chevronLeft" size={18} />
              </button>
              <span aria-current="page" className="facility-pagination__current">
                Page {pageResult.page} of {totalPages}
              </span>
              <button
                aria-label="Next page"
                className="facility-pagination__button"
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
        <div aria-live="polite" className="facility-notification" role="status">
          <span aria-hidden="true" className="facility-notification__marker">✓</span>
          <p>{notification}</p>
          <button
            aria-label="Dismiss mock facility notification"
            onClick={() => setNotification('')}
            type="button"
          >
            ×
          </button>
        </div>
      )}

      <FacilityFormDialog
        facility={formState?.facility ?? null}
        key={formInstance}
        mode={formState?.mode ?? 'add'}
        onClose={() => setFormState(null)}
        onSave={saveFacility}
        open={Boolean(formState)}
      />

      <ConfirmationDialog
        busyLabel="Deactivating..."
        confirmLabel="Deactivate"
        description={
          selectedFacility
            ? `Deactivate ${selectedFacility.name}? Inactive facilities should no longer appear in the mobile location picker after it refreshes. This changes mock data only.`
            : ''
        }
        eyebrow="CONFIRM FACILITY DEACTIVATION"
        errorMessage={actionError}
        isBusy={isDeactivating}
        onCancel={() => {
          setSelectedFacility(null)
          setActionError('')
        }}
        onConfirm={confirmDeactivation}
        open={Boolean(selectedFacility)}
        title="Deactivate facility?"
      />
    </div>
  )
}

export default FacilityManagementPage
