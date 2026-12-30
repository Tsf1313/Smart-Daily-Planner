const { test } = require("node:test");
const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");
const { createApp } = require("../src/app");
const { MemoryStore } = require("../src/store/memory");
const { MysqlStore } = require("../src/store/mysql");

for (const engine of ["memory", "mysql"]) {
  test("Admin handover is consensual, expiring and atomic: " + engine, {
    skip: engine === "mysql" && !process.env.MYSQL_TEST_URL,
  }, async t => {
    const pool = engine === "mysql" && require("mysql2/promise").createPool(process.env.MYSQL_TEST_URL);
    const store = pool ? new MysqlStore(pool) : new MemoryStore();
    const suffix = randomUUID();
    const claims = name => ({
      firebaseUid: name + suffix, name, email: name + suffix + "@example.org",
      authTime: Math.floor(Date.now() / 1000),
    });
    const [a, b, c] = await Promise.all(["Alice", "Bob", "Casey"].map(n => store.getOrCreateProfile(claims(n))));
    const server = createApp({ store, verifyFirebaseToken: async token =>
      token === "old" ? { ...claims("Alice"), authTime: 1 } : claims(token),
    }).listen(0, "127.0.0.1");
    t.after(async () => {
      server.close();
      if (!pool) return;
      try {
        await pool.execute("DELETE FROM admin_handovers WHERE admin_id IN (?,?)", [a.id, b.id]);
        await pool.execute("DELETE FROM admin_actions WHERE acting_admin_id IN (?,?)", [a.id, b.id]);
        await pool.execute("DELETE FROM users WHERE id IN (?,?,?)", [a.id, b.id, c.id]);
      } finally { await pool.end(); }
    });
    if (pool) await pool.execute("UPDATE users SET role='super_admin' WHERE id=?", [a.id]);
    else store.profiles.get(a.id).role = "super_admin";
    if (!server.listening) await new Promise(resolve => server.once("listening", resolve));
    const base = 'http://127.0.0.1:' + server.address().port + '/api/v1';
    const { openPortal } = await import("../../admin/src/services/planner.js");
    const connect = name => openPortal({ getIdToken: async () => name }, () => {}, base);
    const post = async (name, path, payload = {}) => (await fetch(base + path, {
      method: "POST", headers: { Authorization: "Bearer " + name, "Content-Type": "application/json" },
      body: JSON.stringify(payload),
    })).status;
    const invite = (name, recipientId) => post(name, "/admin/handover", { recipientId });
    const accept = (name, id) => post(name, "/me/handover/" + id + "/accept");
    const admin = await connect("Alice");
    const current = async () => (await admin.handover.list()).outgoing[0].id;
    assert.equal(await invite("Casey", b.id), 403);
    assert.equal(await invite("old", b.id), 409);
    assert.equal(await invite("Alice", a.id), 400);
    assert.equal(await invite("Alice", randomUUID()), 409);
    await admin.users.changeUserStatus(c.id, "suspended");
    assert.equal(await invite("Alice", c.id), 409);
    await admin.handover.invite(b.id);
    const first = await current();
    assert.equal(await invite("Alice", b.id), 409);
    assert.equal(await accept("Alice", first), 409);
    await admin.handover.cancel(first);
    assert.equal(await accept("Bob", first), 409);
    await admin.handover.invite(b.id);
    const expired = await current();
    if (pool) await pool.execute("UPDATE admin_handovers SET expires_at=UTC_TIMESTAMP()-INTERVAL 1 HOUR WHERE admin_id=?", [a.id]);
    else store.handovers.get(a.id).expires = 1;
    assert.equal(await accept("Bob", expired), 409);
    await admin.handover.invite(b.id);
    const successor = await connect("Bob");
    assert.equal(successor.statistics, undefined);
    const id = successor.incoming[0].id;
    assert.equal(id, await current());
    await admin.users.changeUserStatus(c.id, "active");
    assert.equal(await accept("Casey", id), 409);
    await admin.users.changeUserStatus(b.id, "suspended");
    assert.equal(await accept("Bob", id), 403);
    await admin.users.changeUserStatus(b.id, "active");

    // Simulate an audit failure after the SQL updates, without changing the schema.
    if (pool) {
      const acquire = pool.getConnection.bind(pool);
      pool.getConnection = async () => {
        const db = await acquire();
        const execute = db.execute.bind(db);
        db.execute = (sql, args) => {
          if (sql.includes("INSERT INTO admin_actions")) throw new Error("audit unavailable");
          return execute(sql, args);
        };
        return db;
      };
      try {
        await assert.rejects(store.changeHandover("accept", b.id, id), /audit unavailable/);
      } finally { pool.getConnection = acquire; }
      assert.equal(await current(), id);
      assert.equal((await connect("Bob")).profile.role, "student");
    }
    const results = await Promise.allSettled([successor.accept(id), successor.accept(id)]);
    assert.equal(results.filter(x => x.status === "fulfilled").length, 1);
    await assert.rejects(admin.statistics(), /Access denied/);
    await assert.rejects(connect("Alice"), /Administrator/);
    const replacement = await connect("Bob");
    assert.equal(replacement.profile.role, "super_admin");
    const events = await replacement.history.listActions({ search: "", actionType: "Transfer Super Admin", page: 1, pageSize: 100 });
    assert.equal(events.items.filter(x => x.actingAdminId === a.id && x.targetId === b.id).length, 1);
    assert.equal(await accept("Bob", id), 409);
    admin.close();
    replacement.close();
    successor.close();
  });
}
