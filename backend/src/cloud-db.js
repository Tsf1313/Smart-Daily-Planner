// One-shot Railway QA job. Never load a developer's .env or fall back to DB_*.
const mysql = require("mysql2/promise");
const { execFileSync } = require("node:child_process");
const path = require("node:path");

function target(env) {
  if (env.MYSQL_TEST_URL || !env.MYSQL_URL || !env.CLOUD_DB_NAME) {
    throw new Error("Set MYSQL_URL and CLOUD_DB_NAME only for the dedicated cloud database.");
  }
  let url;
  try {
    url = new URL(env.MYSQL_URL);
  } catch {
    throw new Error("Invalid database reference.");
  }
  if (url.protocol !== "mysql:" || !url.hostname.endsWith(".railway.internal") ||
      !url.username || !url.password || url.search || url.hash ||
      !/^[A-Za-z0-9_-]+$/.test(env.CLOUD_DB_NAME) ||
      url.pathname !== "/" + env.CLOUD_DB_NAME ||
      ["smart_daily_planner_test", "smartplan_regression_test", "mysql",
        "information_schema", "performance_schema", "sys"].includes(env.CLOUD_DB_NAME.toLowerCase())) {
    throw new Error("Expected a private Railway MySQL URL matching the dedicated database name.");
  }
  return env.MYSQL_URL;
}

function validate(row, env, init) {
  if (row.db !== env.CLOUD_DB_NAME || !row.version.startsWith("8.") || row.charset !== "utf8mb4") {
    throw new Error("Check database name, MySQL 8 version and utf8mb4 charset.");
  }
  if (init && (env.CONFIRM_EMPTY_DB !== row.db || Number(row.tables) !== 0)) {
    throw new Error("Initialization requires an empty database and matching CONFIRM_EMPTY_DB.");
  }
}

async function run(env, init) {
  const uri = target(env);
  const db = await mysql.createConnection(uri);
  try {
    const [[row]] = await db.query(
      "SELECT DATABASE() AS db, VERSION() AS version, @@character_set_database AS charset, " +
      "@@collation_database AS db_collation, (SELECT COUNT(*) FROM information_schema.tables " +
      "WHERE table_schema=DATABASE()) AS `tables`");
    validate(row, env, init);
    console.log("Cloud target verified", row.db, row.version, row.db_collation, row.tables);
    if (init) {
      const [[lock]] = await db.query("SELECT GET_LOCK('smartplan_init', 0) AS acquired");
      if (lock.acquired !== 1) throw new Error("Another migration is running.");
      const [existing] = await db.query("SHOW TABLES");
      if (existing.length) throw new Error("Database is no longer empty.");
    }
    // Use the repository's migration runner and column checks without dotenv.
    for (const file of init ? ["migrate.js", "check-database.js"] : ["check-database.js"]) {
      execFileSync(process.execPath, [path.join(__dirname, file)], {
        env: { MYSQL_URL: uri }, stdio: ["ignore", "inherit", "pipe"],
      });
    }
    console.log("SmartPlan cloud schema verified.");
  } finally {
    await db.end();
  }
}

if (require.main === module) {
  run(process.env, process.argv[2] === "--init").catch(error => {
    // Driver errors may contain credentials or connection data.
    console.error("Cloud database job failed.", error.code || (error.status ? "Review migration or column checks." : "Verify target and confirmation."));
    process.exitCode = 1;
  });
}
module.exports = { target, validate };
