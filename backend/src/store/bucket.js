const { AwsClient } = require("aws4fetch");

function photoBucket(env = process.env) {
  const { PHOTO_BUCKET: bucket, PHOTO_ENDPOINT: endpoint, PHOTO_REGION: region,
    PHOTO_ACCESS_KEY_ID: accessKeyId, PHOTO_SECRET_ACCESS_KEY: secretAccessKey } = env;
  const settings = [bucket, endpoint, region, accessKeyId, secretAccessKey];
  if (settings.every(v => v === undefined) && !env.RAILWAY_PROJECT_ID) return null;
  if (!settings.every(Boolean) || !/^[a-z0-9-]+$/.test(bucket)) {
    throw new Error("Incomplete photo bucket configuration");
  }
  const base = new URL(endpoint);
  if (base.protocol !== "https:" || base.origin + "/" !== base.href) {
    throw new Error("Invalid photo bucket endpoint");
  }
  base.hostname = bucket + "." + base.hostname;
  const client = new AwsClient({ service: "s3", region, accessKeyId, secretAccessKey, retries: 1 });
  async function request(method, key, body, type) {
    if (!/^[a-z0-9/-]+\.(png|jpg)$/.test(key)) throw new Error("Invalid photo key");
    const response = await client.fetch(base.origin + "/smartplan/" + key, {
      method, body, headers: type ? { "Content-Type": type } : {},
      signal: AbortSignal.timeout(20000), redirect: "error",
    });
    if (method === "GET" && response.status === 404) return null;
    if (!response.ok) throw new Error("Photo storage " + method + " failed: " + response.status);
    if (method === "GET") return Buffer.from(await response.arrayBuffer());
  }
  return {
    read: key => request("GET", key),
    write: (key, data, type) => request("PUT", key, data, type),
    remove: key => request("DELETE", key),
  };
}

module.exports = { photoBucket };
