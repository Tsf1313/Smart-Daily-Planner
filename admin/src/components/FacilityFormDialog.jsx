import { useEffect, useRef, useState } from 'react'
import { validateFacilityFields } from '../services/facilityValidation.js'
import './FacilityFormDialog.css'

function getInitialValues(facility) {
  return {
    name: facility?.name ?? '',
    latitude: facility ? String(facility.latitude) : '',
    longitude: facility ? String(facility.longitude) : '',
  }
}

function FacilityFormDialog({ open, mode, facility, onClose, onSave }) {
  const dialogRef = useRef(null)
  const facilityNameRef = useRef(null)
  const [values, setValues] = useState(() => getInitialValues(facility))
  const [fieldErrors, setFieldErrors] = useState({})
  const [formError, setFormError] = useState('')
  const [isSaving, setIsSaving] = useState(false)
  const isEditing = mode === 'edit'

  useEffect(() => {
    const dialog = dialogRef.current
    if (!dialog) return

    if (open && !dialog.open) {
      dialog.showModal()
      facilityNameRef.current?.focus()
    } else if (!open && dialog.open) {
      dialog.close()
    }
  }, [open])

  function updateField(field, value) {
    setValues((currentValues) => ({ ...currentValues, [field]: value }))
    setFieldErrors((currentErrors) => ({ ...currentErrors, [field]: '' }))
    setFormError('')
  }

  async function handleSubmit(event) {
    event.preventDefault()
    const validation = validateFacilityFields(values)
    setFieldErrors(validation.errors)
    setFormError('')
    if (!validation.values) return

    setIsSaving(true)
    try {
      await onSave(validation.values)
    } catch {
      setFormError('Unable to save this mock facility. Check your entries and try again.')
    } finally {
      setIsSaving(false)
    }
  }

  return (
    <dialog
      aria-describedby="facility-form-description"
      aria-labelledby="facility-form-title"
      className="facility-form-dialog"
      onKeyDown={(event) => {
        if (event.key === 'Escape') {
          event.preventDefault()
          if (!isSaving) onClose()
        }
      }}
      onCancel={(event) => {
        event.preventDefault()
        if (!isSaving) onClose()
      }}
      ref={dialogRef}
    >
      <header className="facility-form-dialog__header">
        <div>
          <p className="facility-form-dialog__eyebrow">
            {isEditing ? 'EDIT FACILITY' : 'NEW FACILITY'}
          </p>
          <h2 id="facility-form-title">
            {isEditing ? 'Edit facility' : 'Add facility'}
          </h2>
        </div>
        <button
          aria-label="Close facility form"
          className="facility-form-dialog__close"
          disabled={isSaving}
          onClick={onClose}
          type="button"
        >
          ×
        </button>
      </header>

      <p className="facility-form-dialog__description" id="facility-form-description">
        Enter the facility name and coordinates. Sample coordinates in this preview
        are illustrative and unverified.
      </p>

      <form className="facility-form" noValidate onSubmit={handleSubmit}>
        <div className="facility-form__field">
          <label className="form-label" htmlFor="facility-name">
            Facility Name
          </label>
          <input
            autoComplete="off"
            aria-describedby={fieldErrors.name ? 'facility-name-error' : undefined}
            aria-invalid={Boolean(fieldErrors.name)}
            className="form-input"
            id="facility-name"
            maxLength={150}
            onChange={(event) => updateField('name', event.target.value)}
            ref={facilityNameRef}
            required
            value={values.name}
          />
          {fieldErrors.name && (
            <p className="facility-form__error" id="facility-name-error" role="alert">
              {fieldErrors.name}
            </p>
          )}
        </div>

        <div className="facility-form__coordinates">
          <div className="facility-form__field">
            <label className="form-label" htmlFor="facility-latitude">
              Latitude
            </label>
            <input
              aria-describedby={fieldErrors.latitude ? 'facility-latitude-error' : undefined}
              aria-invalid={Boolean(fieldErrors.latitude)}
              className="form-input"
              id="facility-latitude"
              inputMode="decimal"
              max="90"
              min="-90"
              onChange={(event) => updateField('latitude', event.target.value)}
              placeholder="e.g. 10.1234"
              required
              step="any"
              type="number"
              value={values.latitude}
            />
            {fieldErrors.latitude && (
              <p
                className="facility-form__error"
                id="facility-latitude-error"
                role="alert"
              >
                {fieldErrors.latitude}
              </p>
            )}
          </div>

          <div className="facility-form__field">
            <label className="form-label" htmlFor="facility-longitude">
              Longitude
            </label>
            <input
              aria-describedby={
                fieldErrors.longitude ? 'facility-longitude-error' : undefined
              }
              aria-invalid={Boolean(fieldErrors.longitude)}
              className="form-input"
              id="facility-longitude"
              inputMode="decimal"
              max="180"
              min="-180"
              onChange={(event) => updateField('longitude', event.target.value)}
              placeholder="e.g. 20.1234"
              required
              step="any"
              type="number"
              value={values.longitude}
            />
            {fieldErrors.longitude && (
              <p
                className="facility-form__error"
                id="facility-longitude-error"
                role="alert"
              >
                {fieldErrors.longitude}
              </p>
            )}
          </div>
        </div>

        <div className="facility-form__field">
          <span className="form-label">Status</span>
          <div className="facility-form__status">
            <span
              className={`facility-status-badge facility-status-badge--${
                isEditing && !facility?.isActive ? 'inactive' : 'active'
              }`}
            >
              {isEditing && !facility?.isActive ? 'Inactive' : 'Active'}
            </span>
            <span className="facility-form__hint">
              Status is read-only here. Active facilities can be deactivated from the table.
            </span>
          </div>
        </div>

        {formError && (
          <p className="facility-form__error facility-form__error--form" role="alert">
            {formError}
          </p>
        )}

        <div className="facility-form-dialog__actions">
          <button
            className="facility-form-dialog__cancel"
            disabled={isSaving}
            onClick={onClose}
            type="button"
          >
            Cancel
          </button>
          <button
            className="facility-form-dialog__submit"
            disabled={isSaving}
            type="submit"
          >
            {isSaving ? 'Saving...' : isEditing ? 'Save Changes' : 'Add Facility'}
          </button>
        </div>
      </form>
    </dialog>
  )
}

export default FacilityFormDialog
