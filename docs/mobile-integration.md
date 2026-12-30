# Mobile integration test build

This branch combines the authenticated app from PR #9 with planner and calendar components from PR #6. Run mobile/lib/main.dart. The separate planner_ui_demo.dart still uses sample data.

## Setup

Use Node 22+, Flutter 3.50 and a dedicated development MySQL database. Keep backend/.env, Firebase credentials and mobile/config/android.local.json local. Check DB_HOST, DB_PORT, DB_USER, DB_PASSWORD and DB_NAME before migrating. The migration runner uses these fields, even when the server uses MYSQL_URL. Both configurations must point to the same development database. Back it up first. Migration 003 adds category and priority to entries, with Study and medium as defaults.

In backend run npm ci, npm run migrate, npm test and npm start. In mobile run flutter pub get, flutter analyze and flutter test. With backend dependencies installed, flutter test tool/planner_api_test.dart starts a temporary Express process with a stub verifier and an in-memory store. This test does not require a live Firebase account.

For Android use flutter run -t lib/main.dart --dart-define-from-file=config/android.local.json. Use 10.0.2.2 for the emulator host or adb reverse tcp:3000 tcp:3000 for 127.0.0.1. For real devices use a reachable HTTPS server.

## Acceptance checks

1. Sign in. Create a deadline with priority and category. Restart both app and server. Verify the task survives. Check isolation with a second account.
2. Add a weekly Monday routine at 09:00–11:00. Complete Monday in Calendar. Check the next Monday remains pending and Tuesday has no occurrence. Overdue counts include missed date-only deadlines and unfinished routines whose time ended today. Past recurring sessions do not roll forward.
3. Open Tasks, edit an entry, then check Home and daily, weekly and monthly Calendar. Confirm deletion from task details.
4. Set emulator GPS near a facility in the database. Confirm location permission, map selection and a JPEG or PNG under 5 MB. The map uses OpenStreetMap. Check the saved attachment after restart.
5. Grant Android notification permission. Test a routine starting in 17 minutes with a 15-minute alert. The schedule uses Malaysia time. Date-only deadlines use 23:59. The next 60 reminders within 30 days are scheduled on sync. Android can delay inexact alarms. Check that one notification arrives while minimized. Repeat with a fresh task after swiping the app away from Recents, then after reboot. Avoid Android Force stop during delivery tests. Check that completing or deleting a task and signing out cancel its reminders after sync.
   Compare Home and Alerts with a missed one-off routine from yesterday and a missed daily routine today. Expect one overdue card per undismissed routine. Check the original date and end time, then complete today's repeat. Its next reminder should appear if enabled. At midnight MYT only the one-off remains overdue. Read and dismissed alerts can make the unread count differ from Home.
6. After a successful refresh, stop the backend and refresh. Check read-only per-account cached entries and restore connectivity. The cache uses files, not SQLite.

7. In Profile, save a picture and reopen the app. Change or remove it, then check another account. The backend stores pictures in the avatars folder under PHOTO_STORAGE_DIR.
8. In Profile → App Preferences, choose a default reminder and change the first weekday. Reopen the app and verify that only this account on this device retains those choices. New tasks use the default. Existing reminders retain their individual settings. Turning off Task Reminders cancels scheduled local alerts. Deadline and overdue cards remain visible.
9. Add two routines at the same time. In Weekly, tap the count to select either routine. Complete one occurrence and check that the next occurrence remains pending. Daily and Weekly respect the week-start setting. The monthly picker follows the device locale.

## Scope

GET /api/v1/planner?page=1&pageSize=100 provides user-scoped entries with completion dates. Existing dashboard endpoints remain available. Task changes require online access. Device-level checks and real MySQL persistence still need validation. This build uses OpenStreetMap and local Android notifications. Google Maps and cloud push notifications are outside this build.

## Home dashboard architecture and design

The signed-in Home tab uses MVVM. StudentShell supplies the authenticated LivePlanner through the TaskStore interface. DashboardViewModel listens to that repository and derives a read-only DashboardState from one clock reading. The shell's minute refresh keeps time-sensitive counts current. DashboardScreen renders the state and forwards add and completion actions to the view model. The repository still owns API requests, offline storage and account isolation. The standalone demo uses the same view with sample data.

Today's progress counts completed occurrences divided by today's eligible tasks. Overdue items appear separately. Future incomplete deadlines are ordered by date. The dashboard retains full scrolling lists and the add button. Deadline cards show dates, while routine cards can show time ranges.

Visual references are Shah's [Home frame](https://www.figma.com/design/kBZs0Ptz7weeHdGTCEFivw/Smart-Daily-Planner-UI-UX?node-id=11-8) and [colour and type guide](https://www.figma.com/design/kBZs0Ptz7weeHdGTCEFivw/Smart-Daily-Planner-UI-UX?node-id=28-2598). The shared app theme uses the bundled Poppins family.

From the mobile directory, run `flutter test test/dashboard_view_model_test.dart test/dashboard_repeat_test.dart` to check Home calculations, read-only behavior, narrow screens and long lists.

## Phase 5C checklists

Back up the planner database, run `npm run migrate` and `npm run db:check` in backend, then restart Express. Migration 005 adds a nullable JSON column for ordered subtasks and a checklist version on entries. Existing tasks start empty. Removing an entry also removes its checklist.

- Add or edit up to 50 subtasks of 150 UTF-16 code units each. Save the parent form to apply changes. Renaming preserves checks. Removing an item removes its history for every date.
- POST entries accepts a subtasks array of objects with title. PATCH returns a conflict (409) for stale checklistVersion. Send the current version and complete ordered list with IDs for retained items. Omit subtasks to leave the checklist unchanged.
- PUT entries/{entryId}/subtasks/{itemId}/completion takes isCompleted and, for routines, date in YYYY-MM-DD. The template is shared across the routine. Checks belong to individual dates. Parent completion is independent.
- Test a deadline with three items, check two and expect 67%. Rename one and restart. Verify a daily routine shows separate counts on adjacent dates in Calendar. Disconnect after refreshing and check the cached list is read-only.

## Phase 5D acceptance checks

Run `npm run migrate` and `npm run db:check` in backend before starting the updated API. Migration 006 adds entries.due_time and the saved_locations table.

1. Create a deadline at 15:00 Malaysia time with a 30-minute reminder. Verify 14:30 in Alerts and check that unfinished work becomes overdue after 15:00. Clear the time and verify reminders use 23:59 again. A 00:05 deadline with a 15-minute reminder should alert at 23:50 the previous day.
2. Select Monday, Wednesday and Friday for a weekly routine and verify the dates and reminders through the inclusive repeat end date.
3. From Attach Location, use Pin on map, name the pin and tap the bookmark. Tap Confirm Location. Open Saved locations from a second task and select it without GPS. Verify another account cannot access the bookmark. Removing it leaves existing task locations intact.
4. Complete a task from Home, Tasks or Task Details. Tap Undo within five seconds and refresh. Verify the same task or routine date returns to its previous state.

The API accepts dueTime as HH:mm in Malaysia time alongside dueDate. Passing null clears it. Omitting it on PATCH preserves the previous value. The existing due_at date representation is unchanged. GET and POST /api/v1/saved-locations list and save private copies of names and coordinates. Saving the same coordinates again updates the name. DELETE /api/v1/saved-locations/{id} removes an owned bookmark. The saved locations list requires a connection.
