// Use the same database selection for the API, migrations, seeds and checks.
function databaseOptions(env = process.env) {
  const defaults = { timezone: "Z", dateStrings: true };
  if (env.MYSQL_URL) return { ...defaults, uri: env.MYSQL_URL };
  if (!env.DB_USER || !env.DB_NAME) {
    throw Object.assign(new Error("Configure MYSQL_URL or DB_USER and DB_NAME."), {
      code: "MYSQL_CONFIG_MISSING",
    });
  }
  return {
    ...defaults,
    host: env.DB_HOST || "127.0.0.1",
    port: Number(env.DB_PORT || 3306),
    user: env.DB_USER,
    password: env.DB_PASSWORD || "",
    database: env.DB_NAME,
  };
}

module.exports = { databaseOptions };
