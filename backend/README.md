# Planner backend

The Express API verifies Firebase ID tokens and uses MySQL for normal application
storage. Automated tests inject the in-memory store.

## Run locally

1. Install Node.js 22 or newer and run `npm ci` in this directory.
2. Create the database and application user:

   ```sql
   CREATE DATABASE smart_daily_planner CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
   CREATE USER 'sdp'@'localhost' IDENTIFIED BY 'change-me';
   GRANT ALL PRIVILEGES ON smart_daily_planner.* TO 'sdp'@'localhost';
   ```
3. Copy `.env.example` to `.env`. Set the MySQL connection values and Firebase
   Admin credentials. Keep `.env` and service-account credentials out of Git.
4. Run `npm run migrate`, then `npm start`.

The server checks MySQL before listening. It does not fall back to memory if the
database is missing or unavailable; startup fails with a connection error.

Configure MySQL either with `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD` and
`DB_NAME`, or with `MYSQL_URL`. Special characters in URL credentials must be
percent-encoded. Firebase Admin accepts `FIREBASE_SERVICE_ACCOUNT` as JSON or
`GOOGLE_APPLICATION_CREDENTIALS` as a file path.

## Entries API

All requests use `Authorization: Bearer <Firebase ID token>`. Ownership is
derived from the verified token.

The dashboard can load all of the signed-in student's deadlines without date
filters:

```http
GET /api/v1/entries
```

The response is `200` with a `data` array containing only `id`, `title` and
date-only `dueDate` fields. An empty deadline list is returned as `{"data":[]}`.
Deadlines written by the earlier `planner_deadlines` schema remain visible;
new deadlines are stored in the unified `entries` table.

Create a deadline with a calendar date:

```json
{
  "kind": "deadline",
  "title": "Submit MAD report",
  "dueDate": "2026-11-30"
}
```

The existing timestamp-based `dueAt` form and routine entry contract remain
supported. Date-range `GET /api/v1/entries?from=...&to=...` requests continue to
support deadlines and routines; bounds may be date-only or ISO 8601 timestamps.

## Database verification

Run `npm run db:check` to read the selected database's metadata. It checks the
required columns in nine tables without reading student data or changing the
database. Missing columns or a connection failure produce a nonzero exit code.
This check does not validate column types, constraints, or existing records.

The server, check, migrations and seed use the same settings. A nonempty
`MYSQL_URL` takes precedence over the individual `DB_*` variables. Check the
target before running migrations. Use `npm run seed` only for sample data in
a development database. Back up `PHOTO_STORAGE_DIR` (default
`backend/storage/photos` when started from this directory) alongside MySQL.

## Tests

Run `npm test` for the default suite. Four MySQL integration tests are skipped
unless `MYSQL_TEST_URL` is set in the shell. Use a dedicated disposable database.
The tests create and remove temporary users and entries. They inject test identities
in place of Firebase and cover Express restarts, routine edits and concurrent access
by five students.

For an empty disposable database, set `MYSQL_TEST_URL` privately in your shell,
then run this from the backend folder in PowerShell. The subshell restores your
usual database configuration when it exits.

```powershell
if (-not $env:MYSQL_TEST_URL) { throw 'Set MYSQL_TEST_URL to a separate test database first.' }
cmd.exe /d /c 'set "MYSQL_URL=%MYSQL_TEST_URL%" && npm run migrate && npm run db:check && npm test'
```

## Account synchronization and statistics

Back up MySQL and photo storage before an upgrade. Stop the old server, check
the selected database, run `npm ci`, `npm run migrate`, then `npm run db:check`.
Start the updated backend before updating mobile clients. Migration 004 creates
two tables and adds nullable completion times without fabricating historical data.
Reopening clears the timestamp. Completing the same item again while it is already
complete preserves its original time.

All paths below use the `/api/v1` prefix and require a Firebase bearer token.

| Method and path | Contract |
| --- | --- |
| GET /me/state | Returns the signed-in user's preferences and read or dismissed alerts. The first planner page also includes this as accountState with includeState=1. |
| PUT /me/preferences | Replace settings with enabled and monday booleans and minutes set to null, 15 or 30. |
| PUT /me/notifications | Mark up to 100 keys as read. Set dismiss to true to hide them. Repeated reads preserve dismissal. |
| GET /admin/statistics | Super admin only. Returns users, tasks and facilities aggregates. |
| GET /admin/statistics/users | Student counts by active and suspended status. |
| GET /admin/statistics/tasks | Saved definitions by type and today's completed and pending counts. |

Alert keys use `Type:entry-uuid:YYYY-MM-DDTHH:mm` in Malaysian wall time.
Type is Deadline, Overdue or Reminder. Deadline and Overdue use the due date
at midnight. Reminder uses its scheduled reminder minute. History records
interactions, not proof that the operating system delivered a notification.
Deleting an entry removes its alert records. Mobile caches settings per account
and retries pending settings or alert updates on refresh. The last settings
write wins. Offline task editing remains disabled.

Task totals count rows in entries, with each recurring definition counted once.
Today's counts use deadlines due today and stored routine occurrences for today
in Malaysia. Unfinished routines past their end time are excluded. Legacy
planner_deadlines records are excluded from these aggregates.

The backend test script runs test files sequentially because separate MySQL suites can temporarily suspend students in the same isolated schema while another test checks global totals. Point MYSQL_TEST_URL only to a disposable, migrated test database.
