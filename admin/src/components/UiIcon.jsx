const iconShapes = {
  overview: (
    <>
      <rect x="3.5" y="3.5" width="7" height="7" rx="1.5" />
      <rect x="13.5" y="3.5" width="7" height="7" rx="1.5" />
      <rect x="3.5" y="13.5" width="7" height="7" rx="1.5" />
      <rect x="13.5" y="13.5" width="7" height="7" rx="1.5" />
    </>
  ),
  users: (
    <>
      <circle cx="9" cy="8" r="3.5" />
      <path d="M2.8 20v-1.6A4.4 4.4 0 0 1 7.2 14h3.6a4.4 4.4 0 0 1 4.4 4.4V20" />
      <path d="M16 4.8a3.5 3.5 0 0 1 0 6.7m2 2.7a4.4 4.4 0 0 1 3.2 4.2V20" />
    </>
  ),
  suspendAccount: (
    <>
      <circle cx="9" cy="8" r="3.5" />
      <path d="M2.8 20v-1.6A4.4 4.4 0 0 1 7.2 14h3.6a4.4 4.4 0 0 1 4.4 4.4V20" />
      <path d="M17 16h5" />
    </>
  ),
  reactivateAccount: (
    <>
      <circle cx="9" cy="8" r="3.5" />
      <path d="M2.8 20v-1.6A4.4 4.4 0 0 1 7.2 14h3.6a4.4 4.4 0 0 1 4.4 4.4V20" />
      <path d="M19 14v7m-3.5-3.5h7" />
    </>
  ),
  facilities: (
    <>
      <path d="M4 21V5.8a1.8 1.8 0 0 1 1.2-1.7l6-2a1.8 1.8 0 0 1 2.3 1.7V21" />
      <path d="M13.5 9h4.8a1.7 1.7 0 0 1 1.7 1.7V21M2 21h20" />
      <path d="M7.5 7h1m-1 4h1m-1 4h1m4-8h1m-1 4h1m4 2h1m-1 4h1" />
    </>
  ),
  facilityAdd: (
    <>
      <path d="M4 21V5.8a1.8 1.8 0 0 1 1.2-1.7l6-2a1.8 1.8 0 0 1 2.3 1.7V21" />
      <path d="M13.5 10h4.8a1.7 1.7 0 0 1 1.7 1.7V21M2 21h20" />
      <path d="M7.5 7h1m-1 4h1m6-5h7m-3.5-3.5v7" />
    </>
  ),
  facilityEdit: (
    <>
      <path d="M4 20h4L19.2 8.8a2.1 2.1 0 0 0-4-4L4 16v4Z" />
      <path d="m13.7 6.3 4 4" />
    </>
  ),
  facilityDeactivate: (
    <>
      <path d="M4 21V5.8a1.8 1.8 0 0 1 1.2-1.7l6-2a1.8 1.8 0 0 1 2.3 1.7V21" />
      <path d="M13.5 10h4.8a1.7 1.7 0 0 1 1.7 1.7V21M2 21h20" />
      <path d="m16 13 3.5 3.5m0-3.5L16 16.5" />
    </>
  ),
  history: (
    <>
      <path d="M3.3 8A9 9 0 1 1 3 12" />
      <path d="M3.3 3.8V8h4.2M12 7v5l3.2 2" />
    </>
  ),
  logout: (
    <>
      <path d="M10 4H5.5A1.5 1.5 0 0 0 4 5.5v13A1.5 1.5 0 0 0 5.5 20H10" />
      <path d="M14 8l4 4-4 4m4-4H9" />
    </>
  ),
  menu: <path d="M4 6h16M4 12h16M4 18h16" />,
  close: <path d="m6 6 12 12M18 6 6 18" />,
  arrow: <path d="M5 12h14m-6-6 6 6-6 6" />,
  shield: (
    <>
      <path d="M12 3 19 6v5c0 4.4-2.8 8-7 10-4.2-2-7-5.6-7-10V6l7-3Z" />
      <path d="m9 12 2 2 4-4" />
    </>
  ),
  server: (
    <>
      <rect x="3" y="4" width="18" height="6" rx="2" />
      <rect x="3" y="14" width="18" height="6" rx="2" />
      <path d="M7 7h.01M7 17h.01m4-10h6m-6 10h6" />
    </>
  ),
  search: (
    <>
      <circle cx="10.8" cy="10.8" r="6.3" />
      <path d="m15.4 15.4 4.1 4.1" />
    </>
  ),
  chevronLeft: <path d="m14.5 18-6-6 6-6" />,
  chevronRight: <path d="m9.5 18 6-6-6-6" />,
}

function UiIcon({ name, size = 20 }) {
  return (
    <svg
      aria-hidden="true"
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth="1.7"
      strokeLinecap="round"
      strokeLinejoin="round"
    >
      {iconShapes[name]}
    </svg>
  )
}

export default UiIcon
