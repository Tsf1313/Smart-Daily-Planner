const { test } = require("node:test");
const assert = require("node:assert/strict");
const mysql = require("mysql2/promise");
const { randomUUID } = require("node:crypto");
const { photoBucket } = require("../src/store/bucket");
const { MysqlStore } = require("../src/store/mysql");

const config = { PHOTO_BUCKET: "test", PHOTO_ENDPOINT: "https://storage.example",
  PHOTO_REGION: "auto", PHOTO_ACCESS_KEY_ID: "test", PHOTO_SECRET_ACCESS_KEY: "test" };

test("Only unconfigured local development falls back to disk", () => {
  assert.equal(photoBucket({}), null);
  assert.throws(() => photoBucket({ RAILWAY_PROJECT_ID: "qa" }));
  assert.throws(() => photoBucket({ PHOTO_BUCKET: "qa" }));
  assert.throws(() => photoBucket({ ...config, PHOTO_ENDPOINT: "http://storage.example" }));
});

test("S3 requests are signed and distinguish missing images from access errors", async t => {
  const bucket = photoBucket(config);
  t.mock.method(global, "fetch", async req => {
    assert.equal(req.url, "https://test.storage.example/smartplan/avatars/test.png");
    assert.match(req.headers.get("authorization"), /^AWS4-HMAC-SHA256 /);
    return new Response(null, { status: req.method === "GET" ? 404 : 403 });
  });
  assert.equal(await bucket.read("avatars/test.png"), null);
  await assert.rejects(bucket.write("avatars/test.png", Buffer.from("abc"), "image/png"), /403/);
  await assert.rejects(bucket.read("../outside.png"), /Invalid/);
});

test("MySQL metadata and private images survive reopening, with owner isolation and cleanup",
  { skip: !process.env.MYSQL_TEST_URL }, async t => {
    const objects = new Map();
    const bucket = {
      write: (key, bytes) => objects.set(key, bytes),
      read: key => objects.get(key) || null,
      remove: key => objects.delete(key),
    };
    const open = () => new MysqlStore(mysql.createPool(process.env.MYSQL_TEST_URL), bucket);
    let store = open();
    const owner = (await store.getOrCreateProfile({ firebaseUid: randomUUID() })).id;
    t.after(async () => {
      await store.pool.execute("DELETE FROM photos WHERE owner_id=?", [owner]);
      await store.pool.execute("DELETE FROM users WHERE id=?", [owner]);
      await store.close();
    });
    const other = randomUUID();
    const bytes = Buffer.from("test");
    const file = { buffer: bytes, size: bytes.length, mimetype: "image/png" };
    await assert.rejects(store.createPhoto(other, file), { code: "ER_NO_REFERENCED_ROW_2" });
    assert.equal(objects.size, 0);
    await store.setAvatar(owner, bytes);
    const photo = await store.createPhoto(owner, file);
    await store.close();
    store = open();
    assert.equal(await store.getAvatar(other), null);
    assert.equal(await store.getPhoto(other, photo.id), null);
    assert.equal(await store.deletePhoto(other, photo.id), false);
    assert.deepEqual(await store.getAvatar(owner), bytes);
    assert.deepEqual((await store.getPhoto(owner, photo.id)).data, bytes);
    await store.setAvatar(owner, null);
    assert.equal(await store.deletePhoto(owner, photo.id), true);
    assert.equal(objects.size, 0);
  });

test("Shared, replaced, detached and deleted photos respect the final reference",
  { skip: !process.env.MYSQL_TEST_URL }, async t => {
    const objects = new Set();
    const store = new MysqlStore(mysql.createPool(process.env.MYSQL_TEST_URL), {
      write: key => objects.add(key), remove: key => objects.delete(key),
    });
    const owner = (await store.getOrCreateProfile({ firebaseUid: randomUUID() })).id;
    t.after(async () => {
      await store.pool.execute("DELETE FROM entries WHERE owner_id=?", [owner]);
      await store.pool.execute("DELETE FROM photos WHERE owner_id=?", [owner]);
      await store.pool.execute("DELETE FROM users WHERE id=?", [owner]);
      await store.close();
    });
    const upload = async () => (await store.createPhoto(owner, {
      mimetype: "image/png", buffer: Buffer.from("test"), size: 4,
    })).id;
    const create = photoId => store.createEntry(owner, {
      kind: "deadline", title: "photo", dueAt: "2030-01-01", photoId,
    });
    const first = await upload();
    const a = await create(first);
    const b = await create(first);
    assert.equal(await store.deleteEntry(randomUUID(), a.id), false);
    await store.setDeadlineCompletion(owner, a.id, true);
    await store.setDeadlineCompletion(owner, a.id, false);
    await store.deleteEntry(owner, a.id);
    assert.equal(await store.ownsPhoto(owner, first), true);
    const second = await upload();
    await store.updateEntry(owner, b.id, { photoId: second });
    assert.equal(await store.ownsPhoto(owner, first), false);
    await assert.rejects(create(first), { code: "PHOTO_NOT_FOUND" });
    assert.equal(objects.size, 1);
    await store.updateEntry(owner, b.id, { photoId: null });
    assert.equal(objects.size, 0);
    const c = await create(await upload());
    await store.deleteEntry(owner, c.id);
    assert.equal(objects.size, 0);
  });
