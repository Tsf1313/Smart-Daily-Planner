// Run once with "write" before redeploy and "verify" after. No account data.
const { photoBucket } = require("./store/bucket");
const assert = require("node:assert/strict");

async function run(mode, id) {
  assert.match(id, /^[a-f0-9]{32}$/);
  const bucket = photoBucket();
  const key = "checks/" + id + ".png";
  const bytes = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=", "base64");
  if (mode === "write") await bucket.write(key, bytes, "image/png");
  else assert.equal(mode, "verify");
  assert.deepEqual(await bucket.read(key), bytes);
  if (mode === "verify") {
    await bucket.remove(key);
    assert.equal(await bucket.read(key), null);
  }
  console.log("Photo check passed:", mode);
}
run(...process.argv.slice(2)).catch(error => {
  console.error("Photo check failed:", error.message.slice(0, 100));
  process.exitCode = 1;
});
