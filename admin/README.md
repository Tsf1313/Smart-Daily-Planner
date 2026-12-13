# SmartPlan Super Admin Frontend

The `admin/` directory contains the React frontend for the SmartPlan Super Admin portal. It currently provides the login experience and a development-only preview of the administration pages. Authentication, authorization, API access, and persistent data are not connected.

## Implemented features

- Responsive Super Admin login UI with required-field and email-format validation, password visibility toggle, and visible authentication-not-connected messaging.
- Development preview dashboard, sidebar navigation, and quick actions.
- User Management preview with mock search, status filtering, pagination, and confirmation-based suspend/reactivate actions.
- Facility Management preview with mock search/filtering, add/edit/deactivate workflows, coordinate validation, and confirmation dialogs.
- Read-only Action History preview with mock records, administrator/target search, action filtering, newest-first ordering, Malaysia-time display, and pagination.
- Shared design tokens, Poppins-first typography, reusable form and dialog styles, responsive layouts, and accessible focus/keyboard behavior.

All management data and mutation services are fictional, in-memory development previews. They do not make backend requests.

## Technology stack

- React 19 and JavaScript ES modules
- Vite 8
- React Router 7
- CSS
- ESLint 10
- npm

## Install and run

Use a Node.js release supported by the installed Vite version and npm. From the repository root:

```sh
cd admin
npm install
npm run dev
```

Open the local URL reported by Vite (normally `http://localhost:5173/`). Do not start a duplicate Vite server if one is already running.

Available checks:

```sh
npm run lint
npm run build
```

There is no automated browser-test script configured in `package.json`; browser scenarios below were checked manually against the development server.

## Development preview routes

These routes are only available when running Vite in development mode:

| Route | Page |
| --- | --- |
| `/` | Super Admin Login |
| `/preview` | Overview Dashboard |
| `/preview/users` | User Management |
| `/preview/facilities` | Facility Management |
| `/preview/actions` | Action History |

Use the clearly labeled **Preview Dashboard — Development only** link on the login page or the sidebar navigation. Preview sign out returns to `/`. The preview is not authentication and must not be used with real accounts or data.

## Mock data limitations

- User names and `example.com` addresses are fictional.
- Facility names and coordinates are illustrative and unverified; they must not be treated as confirmed campus locations.
- Initial Action History entries are fictional UI samples, not records of earlier operations. Successful preview mutations append mock records in memory.
- Mock state resets on a full page reload and is not shared with the mobile app or backend.
- No passwords, tokens, private student tasks, or photos are stored in the mock services.
- Facility reactivation is not implemented; the documented facility admin operation is deactivation.

## Folder structure

```text
admin/
├── public/
├── src/
│   ├── assets/
│   ├── components/
│   ├── layouts/
│   ├── pages/
│   ├── services/
│   ├── styles/
│   ├── App.jsx
│   ├── index.css
│   └── main.jsx
├── .gitignore
├── eslint.config.js
├── index.html
├── package.json
├── package-lock.json
└── vite.config.js
```

There is no authentication provider or `src/auth/` implementation yet; Firebase integration is pending.

## API contract references

- [Team Development Agreement](../docs/team-development-agreement.md)
- [Backend API Contract Proposal](../docs/backend-api-contract-proposal.md)

The proposal lists these admin routes:

- `GET /api/v1/admin/users?search=&page=&pageSize=`
- `PATCH /api/v1/admin/users/{id}/status`
- `GET /api/v1/admin/facilities?active=`
- `POST /api/v1/admin/facilities`
- `PATCH /api/v1/admin/facilities/{id}`
- `GET /api/v1/admin/actions?targetId=`

Protected API calls require a Firebase ID token as a bearer token. The frontend does not call these routes yet. The general contract defines a paginated list envelope and UTC ISO-8601 timestamps ending in `Z`.

The action-history contract still needs confirmation before API integration: exact response item fields, action enum values, administrator/target identity fields, search and action-filter parameters, and the route's pagination query parameters are not specified. The documented action route includes optional `targetId`; the base route alone is also commonly described in task notes. Current labels and record fields are mock-only, not proposed wire-contract enums or schemas.

## Handover tasks for TSF

1. Connect the login form to Firebase Authentication without exposing credentials or Firebase service-account keys in the browser.
2. Add authenticated session handling and production route protection. Only allow the management pages after authentication succeeds and the backend confirms Super Admin authorization. Client-side route guards alone are not authorization.
3. Replace the development mock user, facility, and action-history services in `src/services/` with API-backed services following the agreed contract. Send Firebase ID tokens to protected endpoints and handle authentication, forbidden, validation, and network errors.
4. Confirm the missing action-history contract details with the backend owner before relying on action fields, enums, filters, or pagination parameters.
5. Ensure production audit records are generated and persisted by the backend, then add integration and authorization tests before enabling protected routes.

TSF must replace the mock services with real API services and enable protected admin routes only after Firebase authentication and backend authorization are implemented. The backend remains the authority for role checks and administrative actions.

## Current production behavior

`npm run build` intentionally includes only the Login page. Development preview routes and the Preview Dashboard link are excluded from production. The production login validates input but does not authenticate, send credentials, or grant access; it reports that authentication is not connected. Do not enable management routes in production until the handover tasks above are complete.

## Known limitations and test results

- Firebase Authentication, backend API integration, database persistence, and production admin route protection remain pending.
- Mock state is volatile and resets on reload. Action-history sample rows are clearly labeled fictional; real audit history is not available.
- The documented action-history response and filter contract is incomplete as noted above.
- Latest frontend checks: `npm run lint` passed; `npm run build` passed.
- Manual browser checks passed for login required/email validation and password visibility; dashboard and navigation; user search by name/email, status filtering, pagination, self-suspension prevention, suspend/reactivate and cancel flows; facility search/filtering, invalid coordinates, add/edit/deactivate and cancel flows; action-history search/filtering, pagination, newest-first order, and records from successful changes. Success notifications and validation/error, empty, and retry states were also checked.
- At 375px viewport width, Login and all preview pages had no page-level horizontal overflow; the wide action table scrolls within its own region. The production bundle was checked for preview-page content and did not contain it.
- `git diff --check` reported no tracked-diff whitespace errors. At the time of this review, `admin/` is untracked in Git, so that command does not check the untracked files; see the handover report.
