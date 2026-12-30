const { test } = require("node:test");
const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");
const { createApp } = require("../src/app");
const { MemoryStore } = require("../src/store/memory");
const { MysqlStore } = require("../src/store/mysql");

for (const database of ["memory", "mysql"]) {
  test("Admin portal and mobile access using " + database, {
    skip: database === "mysql" && !process.env.MYSQL_TEST_URL,
  }, async t => {
    const { openPortal } = await import("../../admin/src/services/planner.js");
    const pool = database === "mysql" && require("mysql2/promise").createPool(process.env.MYSQL_TEST_URL);
    const store = pool ? new MysqlStore(pool) : new MemoryStore();
    const key = randomUUID();
    const claims = name => ({ firebaseUid: name + key, name, email: name + key + "@example.org" });
    const admin = await store.getOrCreateProfile(claims("Manager"));
    const student = await store.getOrCreateProfile(claims("Learner"));
    const app = createApp({ store, verifyFirebaseToken: async token => claims(token) });
    const server = app.listen(0, "127.0.0.1");
    let facility;
    t.after(async () => {
      server.close();
      if (!pool) return;
      try {
        await pool.execute("DELETE FROM admin_actions WHERE acting_admin_id=?", [admin.id]);
        if (facility) await pool.execute("DELETE FROM facilities WHERE id=?", [facility.id]);
        await pool.execute("DELETE FROM users WHERE id IN (?,?)", [admin.id, student.id]);
      } finally { await pool.end(); }
    });
    if (pool) await pool.execute("UPDATE users SET role='super_admin' WHERE id=?", [admin.id]);
    else store.profiles.get(admin.id).role = "super_admin";
    await new Promise(resolve => server.listening ? resolve() : server.once("listening", resolve));
    const base = 'http://127.0.0.1:' + server.address().port + '/api/v1';
    const connect = name => openPortal({ getIdToken: async () => name }, () => {}, base);
    const mobile = path => fetch(base + path, { headers: { Authorization: "Bearer Learner" } });
    await assert.rejects(connect("Learner"), /Administrator/);
    assert.equal((await mobile("/admin/users")).status, 403);
    const portal = await connect("Manager");
    const filters = { page: 1, pageSize: 20, status: "suspended", search: key };
    const before = await portal.statistics();
    await portal.users.changeUserStatus(student.id, "suspended");
    assert.equal((await mobile("/me")).status, 403);
    assert.equal((await portal.users.listUsers(filters)).items[0].id, student.id);
    assert.equal((await portal.users.getSummary()).suspendedUsers, before.users.suspended + 1);
    await portal.users.changeUserStatus(student.id, "active");
    assert.equal((await mobile("/me")).status, 200);
    facility = await portal.facilities.createFacility({ name: key, latitude: 2.3, longitude: 111.8 });
    await portal.facilities.updateFacility(facility.id, { name: "Hall " + key });
    const visible = async () => (await (await mobile("/facilities?latitude=2.3&longitude=111.8")).json())
      .data.items.some(row => row.name === "Hall " + key);
    assert.equal(await visible(), true);
    await portal.facilities.deactivateFacility(facility.id);
    assert.equal(await visible(), false);
    const records = await portal.history.listActions({ ...filters, actionType: "all" });
    assert.equal(records.total, 3);
    assert.ok(records.items.every(row => row.actingAdminName === "Manager"));
    portal.close();
  });
}
