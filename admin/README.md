# SmartPlan Super Admin

The React portal uses Firebase email/password sign-in and the planner API. The backend checks the MySQL role and status on each request. Sessions live in memory and a full page refresh requires signing in again.

## Local setup

1. Start the migrated MySQL backend on port 3000 with the same Firebase project as mobile.
2. From this folder run `npm ci`. Copy `.env.example` to `.env.local` if the latter does not exist.
3. In Firebase project settings select or register a Web app. Copy apiKey, projectId and appId to the corresponding VITE_FIREBASE_* settings. All VITE_* values are public in the build. Never use Admin SDK keys, database credentials or passwords here.
4. Run `npm run dev` and open the printed URL. Restart Vite after changing settings.
5. Use a dedicated Firebase email/password account. The first successful Firebase login requests /api/v1/me and creates a student record if missing. Portal access is denied until a trusted database operator verifies the UID and grants access.

In the correct planner database, replace the placeholder with the dedicated UID from Firebase Authentication. Verify the SELECT returns exactly the intended account before executing the UPDATE.

```sql
SELECT id, email, role, status FROM users WHERE firebase_uid = 'EXACT_UID';
UPDATE users SET role = 'super_admin'
WHERE firebase_uid = 'EXACT_UID' AND role = 'student' AND status = 'active';
```

Sign in again. Keep a separate student account for testing. Never grant the role based on email alone.

## Checks

Run `npm run lint` and `npm run build`. From the backend folder run `npm test` with MYSQL_TEST_URL pointing to a migrated, isolated test database for MySQL coverage.

- Student sign-in must leave the portal locked. Sign out and use Back to verify access stays locked.
- Search for a test student, suspend and refresh the student's mobile planner. Expect denied API access. Reactivate and sign in again.
- Create a test facility near the device, edit and deactivate it. Refresh nearby facilities after each change.
- Review action history and refresh overview counts. Names are current, times use Malaysia time. Student totals exclude administrators. Facility and action filters operate on the full lists returned by the API.

Vite proxies /api to 127.0.0.1:3000 locally. For deployment, configure the Web app variables before building, serve dist over HTTPS, proxy /api to Express and route /admin and its subpaths to index.html. The preview modules are unused by the app.

## Planned Super Admin handover

Apply backend migration 007 before using the new portal. Run npm run migrate and npm run db:check from backend against a backed-up development database, then start the API and portal. Both people must use the same backend, database and Firebase project. Two separate local databases cannot share an invitation.

1. Agree on the successor privately. Use a dedicated account with its own Firebase sign-in. Sign into the planner or try the portal once to create the student row. Verify the exact account with the person before inviting them.
2. The outgoing Super Admin signs in again and opens User Management. Find the active account, choose Transfer access, check the identity and acknowledge the change. Choose Confirm invitation. A pending invitation lasts 24 hours. No email is sent. Tell the recipient to open this portal. The current administrator keeps access and may cancel from User Management.
3. The successor signs into the portal with their own credentials, checks the outgoing email, and chooses Accept transfer. They can sign out without accepting. Invitation creation and acceptance require a sign-in within the last five minutes. Sign in again if prompted.
4. Sign in again as the successor. Verify User Management and Action History. The outgoing account is now a student and its next admin API request is denied. An open portal also checks access on focus and every 30 seconds. No passwords, planner records, photos or Firebase project permissions are transferred.
5. For testing, repeat in reverse to restore the original administrator. If the original admin has already departed without initiating a transfer, contact the authorized database operator for recovery. There is no public self-promotion endpoint.

Only the authenticated invitee can accept. Acceptance locks both user rows, rechecks the active roles and expiry, consumes the invitation, swaps permissions and writes the history entry in one MySQL transaction. Other Super Admin accounts are unchanged. History shows the outgoing administrator and the recipient. The student totals can change if either account's status subsequently changes.
