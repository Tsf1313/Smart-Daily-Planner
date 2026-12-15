const { test } = require("node:test");
const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");
const { createApp } = require("../src/app");
const { MemoryStore } = require("../src/store/memory");
const { MysqlStore } = require("../src/store/mysql");

for (const engine of ["memory", "mysql"]) {
  test("Owner-scoped checklists, edits and dated completion on " + engine, {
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
}
