const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");
const { test } = require("node:test");
const mysql = require("mysql2/promise");
const { createApp } = require("../src/app");
const { MysqlStore } = require("../src/store/mysql");

test("MySQL deadlines survive an Express restart and remain owner-scoped", {
  skip: !process.env.MYSQL_TEST_URL,
}, async (t) => {
  const pool = mysql.createPool(process.env.MYSQL_TEST_URL);
  const store = new MysqlStore(pool);
  const suffix = randomUUID();
  const uidA = `restart-test-a-${suffix}`;
  const uidB = `restart-test-b-${suffix}`;
  const legacyId = randomUUID();
  const servers = [];
  const start = async () => {
    const app = createApp({
      store,
      verifyFirebaseToken: async (token) => {
        if (token === "student-a") return { firebaseUid: uidA, name: "Student A", email: "" };
        if (token === "student-b") return { firebaseUid: uidB, name: "Student B", email: "" };
        throw new Error("Invalid test token.");
      },
    });
    const server = app.listen(0, "127.0.0.1");
    servers.push(server);
    await new Promise((resolve) => server.once("listening", resolve));
    return `http://127.0.0.1:${server.address().port}/api/v1/entries`;
  };
  const closeServers = async () => {
    await Promise.all(servers.filter((server) => server.listening).map((server) =>
      new Promise((resolve, reject) => server.close((error) => error ? reject(error) : resolve())),
    ));
  };
  t.after(async () => {
    await closeServers();
    await pool.execute("DELETE FROM planner_deadlines WHERE id = ?", [legacyId]);
    await pool.execute(
      `DELETE e FROM entries e JOIN users u ON u.id = e.owner_id
       WHERE u.firebase_uid IN (?, ?)`,
      [uidA, uidB],
    );
    await pool.execute("DELETE FROM users WHERE firebase_uid IN (?, ?)", [uidA, uidB]);
    await store.close();
  });

  const firstUrl = await start();
  const created = await fetch(firstUrl, {
    method: "POST",
    headers: { Authorization: "Bearer student-a", "Content-Type": "application/json" },
    body: JSON.stringify({ kind: "deadline", title: "Persistent report", dueDate: "2026-11-30" }),
  });
  assert.equal(created.status, 201);
  const createdData = (await created.json()).data;
  await pool.execute(
    "INSERT INTO planner_deadlines (id, owner_uid, title, due_date) VALUES (?, ?, ?, ?)",
    [legacyId, uidA, "Legacy report", "2026-11-29"],
  );
  await closeServers();

  const restartedUrl = await start();
  const studentA = await fetch(restartedUrl, { headers: { Authorization: "Bearer student-a" } });
  assert.equal(studentA.status, 200);
  assert.deepEqual(await studentA.json(), {
    data: [
      { id: legacyId, title: "Legacy report", dueDate: "2026-11-29" },
      { id: createdData.id, title: "Persistent report", dueDate: "2026-11-30" },
    ],
  });

  const studentB = await fetch(restartedUrl, { headers: { Authorization: "Bearer student-b" } });
  assert.equal(studentB.status, 200);
  assert.deepEqual(await studentB.json(), { data: [] });
});

test("MySQL routine edits remove obsolete future occurrences and preserve completed history", {
  skip: !process.env.MYSQL_TEST_URL,
}, async (t) => {
  const pool = mysql.createPool(process.env.MYSQL_TEST_URL);
  const store = new MysqlStore(pool);
  const uid = `routine-edit-test-${randomUUID()}`;
  let ownerId;
  t.after(async () => {
    if (ownerId) {
      await pool.execute("DELETE FROM entries WHERE owner_id = ?", [ownerId]);
      await pool.execute("DELETE FROM users WHERE id = ?", [ownerId]);
    }
    await store.close();
  });

  const profile = await store.getOrCreateProfile({
    firebaseUid: uid,
    name: "Routine Edit Test",
    email: "",
  });
  ownerId = profile.id;
  const today = new Date(Date.now() + 8 * 60 * 60 * 1000).toISOString().slice(0, 10);
  const addDays = (date, days) => {
    const result = new Date(`${date}T00:00:00Z`);
    result.setUTCDate(result.getUTCDate() + days);
    return result.toISOString().slice(0, 10);
  };
  const todayWeekday = (new Date(`${today}T00:00:00Z`).getUTCDay() + 6) % 7;
  const startDate = addDays(today, -(todayWeekday + 7));
  const repeatUntil = addDays(startDate, 28);
  const routine = await store.createEntry(ownerId, {
    kind: "routine",
    title: "Routine edit test",
    startDate,
    startTime: "20:00",
    endTime: "21:00",
    repeat: "weekly",
    weekdays: [1],
    repeatUntil,
  });
  const before = await store.listOccurrences(ownerId, {
    from: `${startDate}T00:00:00Z`,
    to: `${addDays(repeatUntil, 1)}T00:00:00Z`,
  });
  const completedMonday = before.find((item) => item.date === startDate);
  assert.ok(completedMonday);
  await store.setOccurrenceCompletion(ownerId, completedMonday.id, true);
  const pastOccurrences = (await store.listOccurrences(ownerId, {
    from: `${startDate}T00:00:00Z`,
    to: `${addDays(repeatUntil, 1)}T00:00:00Z`,
  })).filter((item) => item.date < today);
  await store.updateEntry(ownerId, routine.id, { weekdays: [3] });
  const after = await store.listOccurrences(ownerId, {
    from: `${startDate}T00:00:00Z`,
    to: `${addDays(repeatUntil, 1)}T00:00:00Z`,
  });

  for (const pastOccurrence of pastOccurrences) {
    assert.deepEqual(after.find((item) => item.id === pastOccurrence.id), pastOccurrence);
  }
  assert.equal(after.find((item) => item.id === completedMonday.id)?.isCompleted, true);
  assert.equal(after.some((item) => item.date < today &&
    (new Date(`${item.date}T00:00:00Z`).getUTCDay() + 6) % 7 === 2), false);
  assert.equal(after.some((item) => item.date > today &&
    (new Date(`${item.date}T00:00:00Z`).getUTCDay() + 6) % 7 === 0), false);
  assert.ok(after.some((item) => item.date > today &&
    (new Date(`${item.date}T00:00:00Z`).getUTCDay() + 6) % 7 === 2));
});

test("simultaneous students see only their own deadlines and cannot modify another account", {
  skip: !process.env.MYSQL_TEST_URL,
}, async (t) => {
  const { databaseOptions } = require("../src/database");
  const pool = mysql.createPool(databaseOptions({ MYSQL_URL: process.env.MYSQL_TEST_URL }));
  const store = new MysqlStore(pool);
  const students = Array.from({ length: 5 }, () => randomUUID());
  const app = createApp({
    store,
    verifyFirebaseToken: async token => {
      assert.ok(students.includes(token));
      return { firebaseUid: token, name: "Student", email: "" };
    },
  });
  const server = app.listen(0, "127.0.0.1");
  await new Promise(resolve => server.once("listening", resolve));
  t.after(async () => {
    await new Promise(resolve => server.close(resolve));
    try {
      await pool.query("DELETE e FROM entries e JOIN users u ON e.owner_id = u.id WHERE u.firebase_uid IN (?)", [students]);
      await pool.query("DELETE FROM users WHERE firebase_uid IN (?)", [students]);
    } finally {
      await store.close();
    }
  });
  async function request(uid, method, path = "", body) {
    const response = await fetch(`http://127.0.0.1:${server.address().port}/api/v1/entries${path}`, {
      method, headers: { Authorization: "Bearer " + uid, "Content-Type": "application/json" },
      body: JSON.stringify(body),
    });
    return { status: response.status, data: (await response.json()).data };
  }
  const created = await Promise.all(students.map((uid, i) => request(uid, "POST", "", {
    title: "Report " + i, kind: "deadline", dueDate: "2027-01-01",
  })));
  assert.ok(created.every(row => row.status === 201));
  await Promise.all(students.map(async (uid, i) => {
    const path = "/" + created[(i + 1) % students.length].data.id;
    for (const method of ["GET", "PATCH", "DELETE"]) {
      const result = await request(uid, method, path, method === "PATCH" ? { title: "Changed" } : undefined);
      assert.equal(result.status, 404);
    }
  }));
  await Promise.all(students.map(async (uid, i) => {
    const result = await request(uid, "GET");
    assert.equal(result.status, 200);
    assert.deepEqual(result.data, [{ id: created[i].data.id, title: "Report " + i, dueDate: "2027-01-01" }]);
  }));
});

test("MySQL preserves settings, monotonic alert dismissal and completion times across connections", {
  skip: !process.env.MYSQL_TEST_URL,
}, async t => {
  const { databaseOptions } = require("../src/database");
  const open = () => new MysqlStore(mysql.createPool(databaseOptions({ MYSQL_URL: process.env.MYSQL_TEST_URL })));
  let db = open();
  const uids = [randomUUID(), randomUUID()];
  t.after(async () => {
    try {
      await db.pool.query("DELETE e FROM entries e JOIN users u ON u.id=e.owner_id WHERE u.firebase_uid IN (?)", [uids]);
      await db.pool.query("DELETE FROM users WHERE firebase_uid IN (?)", [uids]);
    } finally { await db.close(); }
  });
  const [a, b] = await Promise.all(uids.map(firebaseUid => db.getOrCreateProfile({ firebaseUid })));
  const settings = { enabled: false, minutes: 15, monday: true };
  await db.savePreferences(a.id, settings);
  const day = new Date(Date.now() + 28800000).toISOString().slice(0, 10);
  const task = await db.createEntry(a.id, { kind: "deadline", title: "Quiz", dueAt: day + "T00:00:00Z" });
  const alert = { type: "Deadline", id: task.id, at: day + " 00:00:00" };
  assert.equal(await db.markAlerts(b.id, [alert], true), false);
  await db.markAlerts(a.id, [alert], true);
  await db.markAlerts(a.id, [alert], false);
  const done = await db.setDeadlineCompletion(a.id, task.id, true);
  assert.ok(Number.isFinite(Date.parse(done.completedAt)));
  await db.close();
  db = open();
  assert.deepEqual(await db.accountState(a.id), {
    preferences: settings, alerts: [{ key: "Deadline:" + task.id + ":" + day + "T00:00", dismissed: true }],
  });
  assert.deepEqual(await db.accountState(b.id), { preferences: null, alerts: [] });
  assert.equal((await db.setDeadlineCompletion(a.id, task.id, true)).completedAt, done.completedAt);
  assert.ok((await db.statistics()).tasks.today.completed >= 1);
  assert.equal((await db.setDeadlineCompletion(a.id, task.id, false)).completedAt, null);
  const routine = await db.createEntry(a.id, { kind: "routine", title: "Class", startDate: day,
    repeat: "none", weekdays: [], startTime: "08:00", endTime: "09:00", repeatUntil: day });
  const [occ] = await db.listOccurrences(a.id, { from: day + "T00:00:00Z", to: new Date(Date.parse(day) + 86400000).toISOString() });
  assert.equal(occ.entryId, routine.id);
  const completed = await db.setOccurrenceCompletion(a.id, occ.id, true);
  assert.ok(Number.isFinite(Date.parse(completed.completedAt)));
  assert.equal((await db.setOccurrenceCompletion(a.id, occ.id, true)).completedAt, completed.completedAt);
  assert.equal((await db.setOccurrenceCompletion(a.id, occ.id, false)).completedAt, null);
  await db.deleteEntry(a.id, task.id);
  assert.deepEqual((await db.accountState(a.id)).alerts, []);
});
