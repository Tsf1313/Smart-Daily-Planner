import { useEffect, useRef } from 'react'
import './ConfirmationDialog.css'

function ConfirmationDialog({
  open,
  title,
  description,
  confirmLabel,
  eyebrow = 'CONFIRM ACCOUNT STATUS',
  busyLabel = 'Updating...',
  isBusy,
  errorMessage,
  onCancel,
  onConfirm,
}) {
  const dialogRef = useRef(null)
  const cancelButtonRef = useRef(null)

  useEffect(() => {
    const dialog = dialogRef.current
    if (!dialog) return

    if (open && !dialog.open) {
      dialog.showModal()
      cancelButtonRef.current?.focus()
    } else if (!open && dialog.open) {
      dialog.close()
    }
  }, [open])

  return (
    <dialog
      aria-describedby="account-confirmation-description"
      aria-labelledby="account-confirmation-title"
      className="confirmation-dialog"
      onKeyDown={(event) => {
        if (event.key === 'Escape') {
          event.preventDefault()
          if (!isBusy) onCancel()
        }
      }}
      onCancel={(event) => {
        event.preventDefault()
        if (!isBusy) onCancel()
      }}
      ref={dialogRef}
    >
      <div className="confirmation-dialog__icon" aria-hidden="true">
        <span />
      </div>
      <p className="confirmation-dialog__eyebrow">{eyebrow}</p>
      <h2 id="account-confirmation-title">{title}</h2>
      <p className="confirmation-dialog__description" id="account-confirmation-description">
        {description}
      </p>
      {errorMessage && (
        <p className="confirmation-dialog__error" role="alert">
          {errorMessage}
        </p>
      )}
      <div className="confirmation-dialog__actions">
        <button
          className="confirmation-dialog__cancel"
          disabled={isBusy}
          onClick={onCancel}
          ref={cancelButtonRef}
          type="button"
        >
          Cancel
        </button>
        <button
          className="confirmation-dialog__confirm"
          disabled={isBusy}
          onClick={onConfirm}
          type="button"
        >
          {isBusy ? busyLabel : confirmLabel}
        </button>
      </div>
    </dialog>
  )
}

export default ConfirmationDialog
