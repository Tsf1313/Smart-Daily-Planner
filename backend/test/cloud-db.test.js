const test = require("node:test");
const assert = require("node:assert/strict");
const { target, validate } = require("../src/cloud-db");
const env = {
  MYSQL_URL: "mysql://tester:example@mysql.railway.internal:3306/railway",
  CLOUD_DB_NAME: "railway",
};
const row = { db: "railway", version: "8.4.0", charset: "utf8mb4", tables: 0 };

test("cloud job rejects local, public, test and mismatched targets", () => {
  assert.equal(target(env), env.MYSQL_URL);
  for (const host of ["localhost", "127.0.0.1", "mysql.example.org"]) {
    assert.throws(() => target({ ...env, MYSQL_URL: env.MYSQL_URL.replace("mysql.railway.internal", host) }));
  }
  assert.throws(() => target({ ...env, MYSQL_TEST_URL: "set" }));
  assert.throws(() => target({ ...env, CLOUD_DB_NAME: "another" }));
  assert.throws(() => target({ ...env, MYSQL_URL: env.MYSQL_URL + "?database=other" }));
  assert.throws(() => target({}));
});

test("only explicitly confirmed empty MySQL 8 schemas can be initialized", () => {
  const confirmed = { ...env, CONFIRM_EMPTY_DB: "railway" };
  validate(row, confirmed, true);
  assert.throws(() => validate(row, env, true));
  assert.throws(() => validate({ ...row, tables: 1 }, confirmed, true));
  assert.throws(() => validate({ ...row, version: "5.7" }, confirmed, true));
  assert.throws(() => validate({ ...row, charset: "latin1" }, confirmed, true));
  validate({ ...row, tables: 11 }, env, false);
});
