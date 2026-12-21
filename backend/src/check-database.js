const mysql = require("mysql2/promise");
const { databaseOptions } = require("./database");

const columns = {
  admin_handovers: "admin_id recipient_id invitation_id expires_at",
  user_preferences: "user_id notifications_enabled default_reminder_minutes week_starts_monday updated_at",
  notification_history: "user_id entry_id notification_type scheduled_at is_read is_dismissed created_at",
  users: "id firebase_uid name email role status created_at updated_at",
  saved_locations: "id owner_id name latitude longitude",
  entries: "id due_time subtasks checklist_version owner_id kind title description category priority time_zone reminder_minutes location_facility_id location_name latitude longitude photo_id due_at is_completed completed_at start_date start_time end_time repeat_type weekdays repeat_until created_at updated_at",
  routine_occurrences: "id entry_id occurrence_date start_at end_at is_completed completed_at created_at updated_at",
  photos: "id owner_id mime_type storage_path size_bytes created_at",
  facilities: "id name latitude longitude is_active is_sample created_at updated_at",
  admin_actions: "id acting_admin_id target_type target_id action created_at",
  planner_deadlines: "id owner_uid title due_date",
};

async function check() {
  const db = await mysql.createConnection(databaseOptions());
  try {
    const [rows] = await db.query(
      "SELECT TABLE_NAME AS tbl, COLUMN_NAME AS col FROM information_schema.columns WHERE table_schema = DATABASE()",
    );
    const actual = new Set(rows.map(row => row.tbl + "." + row.col));
    for (const [table, names] of Object.entries(columns)) {
      const missing = names.split(" ").filter(name => !actual.has(table + "." + name));
      console.log(table, missing.length ? "missing " + missing.join(", ") : "OK");
      if (missing.length) process.exitCode = 1;
    }
  } finally {
    await db.end();
  }
}

check().catch(error => {
  console.error("Database check failed", error.code || "Check database configuration");
  process.exitCode = 1;
});
