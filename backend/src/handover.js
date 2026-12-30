const uuid = /^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/;

function fresh(req, res, next) {
  const age = Date.now() / 1000 - req.authTime;
  if (!Number.isInteger(req.authTime) || age < -60 || age > 300) {
    return res.status(409).json({ error: { code: "RECENT_LOGIN_REQUIRED" } });
  }
  next();
}

function respond(res, result) {
  if (!result) return res.status(409).json({ error: { code: "HANDOVER_UNAVAILABLE" } });
  res.json({ data: result });
}

function mountHandover(app, store) {
  // Mounted after the admin middleware. Only the recipient routes use /me.
  app.get("/api/v1/admin/handover", async (req, res) => {
    res.json({ data: { outgoing: await store.handoverFor(req.profile.id, false) } });
  });
  app.get("/api/v1/me/handover", async (req, res) => {
    res.json({ data: { incoming: await store.handoverFor(req.profile.id, true) } });
  });
  app.post("/api/v1/admin/handover", fresh, async (req, res) => {
    const id = req.body?.recipientId;
    if (typeof id !== "string" || !uuid.test(id) || id === req.profile.id) {
      return res.status(400).json({ error: { code: "INVALID_RECIPIENT" } });
    }
    respond(res, await store.changeHandover("invite", req.profile.id, id));
  });
  for (const [path, method, operation] of [
    ["/api/v1/admin/handover/:id", "delete", "cancel"],
    ["/api/v1/me/handover/:id/accept", "post", "accept"],
  ]) {
    app[method](path, ...(operation === "accept" ? [fresh] : []), async (req, res) => {
      if (!uuid.test(req.params.id)) return res.status(400).json({ error: { code: "INVALID_INVITATION" } });
      respond(res, await store.changeHandover(operation, req.profile.id, req.params.id));
    });
  }
}

module.exports = { mountHandover };
