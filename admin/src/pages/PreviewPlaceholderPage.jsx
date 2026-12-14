import UiIcon from '../components/UiIcon.jsx'
import './PreviewPlaceholderPage.css'

function PreviewPlaceholderPage({ icon, title, description }) {
  return (
    <section aria-labelledby="preview-placeholder-title" className="preview-placeholder">
      <span className="preview-placeholder__icon">
        <UiIcon name={icon} size={28} />
      </span>
      <p className="preview-placeholder__eyebrow">DEVELOPMENT PREVIEW</p>
      <h2 id="preview-placeholder-title">{title}</h2>
      <p className="preview-placeholder__description">{description}</p>
      <p className="preview-placeholder__notice">
        This page is a visual placeholder. No management data is loaded or changed.
      </p>
    </section>
  )
}

export default PreviewPlaceholderPage
