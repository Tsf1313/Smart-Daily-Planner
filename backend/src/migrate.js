const fs = require("node:fs");
const path = require("node:path");
const { databaseOptions } = require("./database");
const mysql = require("mysql2/promise");

async function migrate() {
  const connection = await mysql.createConnection({
    ...databaseOptions(),
    multipleStatements: true,
  });
  try {
    const migrations = fs.readdirSync(path.join(__dirname, "..", "migrations"))
      .filter((file) => file.endsWith(".sql"))
      .sort();
    for (const file of migrations) {
      const sql = fs.readFileSync(path.join(__dirname, "..", "migrations", file), "utf8");
      await connection.query(sql);
      console.log(`Applied ${file}`);
    }
  } finally {
    await connection.end();
  }
}

migrate().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
