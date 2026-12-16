const { test } = require("node:test");
const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");
const { createApp } = require("../src/app");
const { MemoryStore } = require("../src/store/memory");
const { MysqlStore } = require("../src/store/mysql");

function withStores(name, run) {
  for (const engine of ["memory", "mysql"]) {
    test(name + " on " + engine, {
      skip: engine === "mysql" && !process.env.MYSQL_TEST_URL,
    }, async t => {
      const pool = engine === "mysql" && require("mysql2/promise").createPool(process.env.MYSQL_TEST_URL);
      const store = pool ? new MysqlStore(pool) : new MemoryStore();
      const uid = randomUUID();
      const app = createApp({ store, verifyFirebaseToken: async token =>
        ({ firebaseUid: uid + token, name: "Checklist test", email: "" }) });
      const server = app.listen(0, "127.0.0.1");
      await new Promise(resolve => server.once("listening", resolve));
      t.after(async () => {
        server.close();
        if (!pool) return;
        try {
          const ids = [uid + "a", uid + "b"];
          await pool.execute("DELETE e FROM entries e JOIN users u ON e.owner_id=u.id WHERE u.firebase_uid IN (?,?)", ids);
          await pool.execute("DELETE FROM users WHERE firebase_uid IN (?,?)", ids);
        } finally { await pool.end(); }
      });
      async function call(method, path, body, status = 200, token = "a") {
        const response = await fetch(`http://127.0.0.1:${server.address().port}/api/v1/${path}`, {
          method, headers: { Authorization: "Bearer " + token, "Content-Type": "application/json" },
          body: JSON.stringify(body),
        });
        const result = await response.json();
        assert.equal(response.status, status, JSON.stringify(result));
        return result.data;
      }
      await run(call);
    });
  }
}

withStores("Owner-scoped checklists, edits and dated completion", async call => {
  const deadline = { kind: "deadline", dueDate: "2027-01-01", title: "Report" };
  for (const title of [" ", "x".repeat(151)]) {
    await call("POST", "entries", { ...deadline, subtasks: [{ title }] }, 400);
  }
  const subtasks = [{ title: " Draft " }, { title: "Submit" }];
  const task = await call("POST", "entries", { ...deadline, subtasks }, 201);
  assert.equal(task.subtasks[0].title, "Draft");
  const path = "entries/" + task.id;
  const id = task.subtasks[0].id;
  const tick = path + "/subtasks/" + id + "/completion";
  await call("PUT", tick, { isCompleted: true }, 404, "b");
  const done = await call("PUT", tick, { isCompleted: true });
  assert.equal(done.isCompleted, false);
  assert.equal(done.subtasks[0].isCompleted, true);
  await call("PATCH", path, { subtasks: [], checklistVersion: 0 }, 409);
  const edited = await call("PATCH", path, {
    checklistVersion: done.checklistVersion, subtasks: [{ id, title: "Outline" }, { title: "Review" }],
  });
  assert.deepEqual(edited.subtasks.map(s => [s.title, s.isCompleted]), [["Outline", true], ["Review", false]]);
  assert.equal((await call("PUT", tick, { isCompleted: false })).subtasks[0].isCompleted, false);
  const routine = await call("POST", "entries", {
    kind: "routine", title: "Read", startDate: "2027-01-04", repeatUntil: "2027-01-11",
    startTime: "08:00", endTime: "09:00", repeat: "weekly", weekdays: [1], subtasks,
  }, 201);
  const routineTick = "entries/" + routine.id + "/subtasks/" + routine.subtasks[0].id + "/completion";
  for (const date of ["2027-01-05", "2027-01-18", null]) {
    await call("PUT", routineTick, { date, isCompleted: true }, 400);
  }
  await call("PUT", routineTick, { date: "2027-01-04", isCompleted: true });
  await call("PUT", routineTick, { date: "2027-01-11", isCompleted: true });
  await call("PUT", routineTick, { date: "2027-01-04", isCompleted: false });
  const page = await call("GET", "planner");
  const saved = page.items.find(row => row.id === routine.id);
  assert.deepEqual(saved.subtasks[0].completedDates, ["2027-01-11"]);
  assert.deepEqual(saved.completedDates, []);
  assert.equal((await call("GET", "planner", undefined, 200, "b")).items.length, 0);
  const cleared = await call("PATCH", path, { checklistVersion: 3, subtasks: [] });
  assert.deepEqual(cleared.subtasks, []);
});

withStores("Deadline time, multiple weekdays and personal saved locations", async call => {
  const task = { title: "Submit", kind: "deadline", dueDate: "2027-01-04", dueTime: "15:00", reminderMinutes: 30 };
  for (const dueTime of ["24:00", "11:60", 123, ""]) {
    await call("POST", "entries", { ...task, dueTime }, 400);
  }
  const row = await call("POST", "entries", task, 201);
  assert.equal(row.dueTime, "15:00");
  const path = "entries/" + row.id;
  await call("PATCH", path, { dueTime: "00:05" });
  const [loaded] = (await call("GET", "planner")).items;
  assert.equal(loaded.dueTime, "00:05");
  assert.equal(loaded.dueDate, task.dueDate);
  assert.equal((await call("PATCH", path, { dueTime: null })).dueTime, null);
  const weekly = await call("POST", "entries", {
    title: "Study", kind: "routine", startDate: task.dueDate, repeatUntil: "2027-01-10",
    startTime: "11:00", endTime: "12:00", repeat: "weekly", weekdays: [1, 3, 5],
  }, 201);
  await call("PATCH", "entries/" + weekly.id, { dueTime: "15:00" }, 400);
  const occurrences = await call("GET", "routine-occurrences?from=2027-01-04&to=2027-01-10");
  assert.deepEqual(occurrences.items.map(o => o.date).sort(), ["2027-01-04", "2027-01-06", "2027-01-08"]);

  const places = "saved-locations";
  const pin = { name: "Library", latitude: 2.34116, longitude: 111.84362 };
  await call("POST", places, { ...pin, latitude: 91 }, 400);
  await call("POST", places, pin);
  await call("POST", places, { ...pin, name: "Reading room" });
  const saved = (await call("GET", places)).items;
  assert.equal(saved.length, 1);
  assert.equal(saved[0].name, "Reading room");
  assert.equal(saved[0].longitude, pin.longitude);
  assert.deepEqual((await call("GET", places, undefined, 200, "b")).items, []);
  await call("PATCH", path, { location: pin });
  await call("DELETE", places + "/" + saved[0].id, undefined, 404, "b");
  await call("DELETE", places + "/" + saved[0].id);
  assert.deepEqual((await call("GET", places)).items, []);
  assert.equal((await call("GET", path)).location.name, pin.name);
});
