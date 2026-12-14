import SmartPlanMark from './SmartPlanMark.jsx'

function PlannerIllustration() {
  return (
    <div className="brand-illustration" aria-hidden="true">
      <div className="illustration-orbit illustration-orbit--one" />
      <div className="illustration-orbit illustration-orbit--two" />
      <div className="illustration-calendar">
        <svg viewBox="0 0 180 180" fill="none">
          <path
            d="M90 14 150 36v43c0 38-25 70-60 82-35-12-60-44-60-82V36l60-22Z"
            fill="url(#shield-gradient)"
            stroke="#fff"
            strokeOpacity=".78"
            strokeWidth="3"
          />
          <path d="M63 61v-8a8 8 0 0 1 16 0v8m22 0v-8a8 8 0 0 1 16 0v8" stroke="#fff" strokeWidth="5" strokeLinecap="round"/>
          <rect x="51" y="61" width="78" height="59" rx="9" fill="#fff"/>
          <path d="M51 78h78" stroke="#EDE9FF" strokeWidth="5"/>
          <circle cx="69" cy="94" r="4" fill="#6C63FF"/>
          <circle cx="90" cy="94" r="4" fill="#6C63FF"/>
          <circle cx="111" cy="94" r="4" fill="#00D9A6"/>
          <circle cx="69" cy="108" r="4" fill="#6C63FF"/>
          <circle cx="90" cy="108" r="4" fill="#00D9A6"/>
          <path d="m85 139 8 8 16-18" stroke="#fff" strokeWidth="6" strokeLinecap="round" strokeLinejoin="round"/>
          <defs>
            <linearGradient id="shield-gradient" x1="30" x2="150" y1="20" y2="160" gradientUnits="userSpaceOnUse">
              <stop stopColor="#fff" stopOpacity=".2"/>
              <stop offset="1" stopColor="#fff" stopOpacity=".06"/>
            </linearGradient>
          </defs>
        </svg>
      </div>
      <span className="illustration-spark illustration-spark--one" />
      <span className="illustration-spark illustration-spark--two" />
      <span className="illustration-dot illustration-dot--one" />
      <span className="illustration-dot illustration-dot--two" />
    </div>
  )
}

function BrandPanel() {
  return (
    <section className="brand-panel" aria-label="SmartPlan administration portal">
      <div className="brand-panel__top">
        <SmartPlanMark className="brand-mark" />
        <span className="brand-name">SmartPlan</span>
        <span className="brand-separator" aria-hidden="true" />
        <span className="brand-product">ADMIN</span>
      </div>

      <div className="brand-panel__content">
        <p className="brand-eyebrow">SMARTER PLANNING STARTS HERE</p>
        <h1 className="brand-heading">Plan Smarter.<br />Manage Better.</h1>
        <p className="brand-description">
          Your dedicated workspace for managing the SmartPlan community and
          keeping campus planning on track.
        </p>
        <PlannerIllustration />
      </div>

      <p className="brand-panel__footer">
        <span className="brand-footer-dot" />
        SmartPlan administration portal
      </p>
    </section>
  )
}

export default BrandPanel
