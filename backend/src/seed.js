const fs = require("node:fs");
const path = require("node:path");
const { databaseOptions } = require("./database");
const mysql = require("mysql2/promise");

async function seed() {
  const connection = await mysql.createConnection({
    ...databaseOptions(),
    multipleStatements: true,
  });
  try {
    const seeds = fs.readdirSync(path.join(__dirname, "..", "seeds"))
      .filter((file) => file.endsWith(".sql"))
      .sort();
    for (const file of seeds) {
      await connection.query(fs.readFileSync(path.join(__dirname, "..", "seeds", file), "utf8"));
      console.log(`Seeded ${file}`);
    }
  } finally {
    await connection.end();
  }
}

seed().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
