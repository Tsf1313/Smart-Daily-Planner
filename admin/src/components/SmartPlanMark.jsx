function SmartPlanMark({ className }) {
  return (
    <span className={className} aria-hidden="true">
      <svg viewBox="0 0 48 48" fill="none">
        <path
          d="M24 5.5 39 11v10.6c0 9.5-6.1 17.3-15 20.2-8.9-2.9-15-10.7-15-20.2V11l15-5.5Z"
          fill="currentColor"
          fillOpacity=".18"
          stroke="currentColor"
          strokeWidth="2"
        />
        <path
          d="M18 19v-2a6 6 0 0 1 12 0v2m-13 0h14a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H17a2 2 0 0 1-2-2V21a2 2 0 0 1 2-2Z"
          stroke="currentColor"
          strokeWidth="2"
          strokeLinecap="round"
          strokeLinejoin="round"
        />
        <path
          d="m20 26 2.5 2.5L28 23"
          stroke="currentColor"
          strokeWidth="2"
          strokeLinecap="round"
          strokeLinejoin="round"
        />
      </svg>
    </span>
  )
}

export default SmartPlanMark
