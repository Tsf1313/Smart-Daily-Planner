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
