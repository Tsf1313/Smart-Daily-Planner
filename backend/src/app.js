const { editChecklist, setProgress } = require("./checklist");
const express = require("express");
const multer = require("multer");
const { MemoryStore } = require("./store/memory");
const { createFirebaseVerifier } = require("./auth");
const { validateLocation, validateEntry, validateFacilitySearch, validatePaging } = require("./validation");
const { mountDeadlines, fail } = require("./deadlines");

function errorResponse(response, status, code, message, details) {
  const body = { error: { code, message } };
  if (details) body.error.details = details;
  return response.status(status).json(body);
}

function createApp(options = {}) {
  const app = express();
  app.disable("x-powered-by");
  app.use(express.json({ limit: "1mb" }));
  app.get("/health", (_request, response) => {
    response.status(200).json({ status: "ok" });
  });

  if (options.verifyUser && options.store) {
    mountDeadlines(app, { verifyUser: options.verifyUser, store: options.store });
    app.use(handleError);
    return app;
  }

  const store = options.store || new MemoryStore();
  const verifyFirebaseToken = options.verifyFirebaseToken || createFirebaseVerifier();

  app.use("/api/v1", async (request, response, next) => {
    if (request.method === "OPTIONS") return next();
    const authorization = request.headers.authorization || "";
    if (!authorization.startsWith("Bearer ")) {
      return errorResponse(response, 401, "UNAUTHENTICATED", "Missing authentication token.");
    }
    let claims;
    try {
      claims = await verifyFirebaseToken(authorization.slice(7));
    } catch (_error) {
      return errorResponse(response, 401, "UNAUTHENTICATED", "Invalid or expired authentication token.");
    }
    try {
      request.profile = await store.getOrCreateProfile(claims);
      if (request.profile.firebaseUid !== claims.firebaseUid) {
        return errorResponse(response, 401, "UNAUTHENTICATED", "Account identity mismatch.");
      }
      request.authTime = claims.authTime;
      if (request.profile.status === "suspended") {
        return errorResponse(response, 403, "ACCOUNT_SUSPENDED", "This account is suspended.");
      }
      next();
    } catch (error) {
      next(error);
    }
  });

  app.get("/api/v1/me", async (request, response) => {
    response.json({ data: request.profile });
  });

  app.get("/api/v1/me/state", async (req, res) => {
    res.json({ data: await store.accountState(req.profile.id) });
  });

  app.put("/api/v1/me/preferences", async (req, res) => {
    const { enabled, monday, minutes } = req.body ?? {};
    if (typeof enabled !== "boolean" || typeof monday !== "boolean" ||
        ![null, 15, 30].includes(minutes)) {
      return errorResponse(res, 400, "VALIDATION_ERROR", "Invalid reminder or calendar settings.");
    }
    const settings = { enabled, monday, minutes };
    await store.savePreferences(req.profile.id, settings);
    res.json({ data: settings });
  });

  app.put("/api/v1/me/notifications", async (req, res) => {
    const { keys, dismiss } = req.body ?? {};
    const invalid = () => errorResponse(res, 400, "VALIDATION_ERROR", "Invalid notification selection.");
    if (!Array.isArray(keys) || !keys.length || keys.length > 100 || typeof dismiss !== "boolean") {
      return invalid();
    }
    const alerts = [];
    for (const key of new Set(keys)) {
      const match = typeof key === "string" &&
        /^(Deadline|Reminder|Overdue):([a-f0-9-]{36}):(\d{4}-\d{2}-\d{2}T\d{2}:\d{2})$/.exec(key);
      if (!match) return invalid();
      const [, type, id, at] = match;
      const instant = new Date(at + ":00Z");
      if (!(instant.getUTCFullYear() >= 1000) || instant.toISOString().slice(0, 16) !== at) return invalid();
      alerts.push({ key, type, id, at: at.replace("T", " ") + ":00" });
    }
    if (!await store.markAlerts(req.profile.id, alerts, dismiss)) {
      return errorResponse(res, 404, "NOT_FOUND", "Entry not found.");
    }
    res.json({ data: { updated: alerts.length } });
  });

  const avatarRoute = "/api/v1/me/avatar";
  app.get(avatarRoute, async (req, res) => {
    const bytes = await store.getAvatar(req.profile.id);
    res.set("Cache-Control", "private, no-store");
    if (!bytes) return res.status(204).end();
    res.set("X-Content-Type-Options", "nosniff").type("image/png").send(bytes);
  });

  app.put(avatarRoute, express.raw({ type: "image/png", limit: "1mb" }), async (req, res) => {
    const bytes = req.body;
    if (!Buffer.isBuffer(bytes) || bytes.length < 45 ||
        bytes.subarray(0, 16).toString("hex") !== "89504e470d0a1a0a0000000d49484452" ||
        bytes.readUInt32BE(16) !== 384 || bytes.readUInt32BE(20) !== 384 ||
        bytes.subarray(-8).toString("hex") !== "49454e44ae426082") {
      return errorResponse(res, 415, "INVALID_AVATAR", "Expected a 384 by 384 PNG.");
    }
    await store.setAvatar(req.profile.id, bytes);
    res.status(204).end();
  });

  app.delete(avatarRoute, async (req, res) => {
    await store.setAvatar(req.profile.id, null);
    res.status(204).end();
  });

  app.patch("/api/v1/me", async (request, response) => {
    const name = request.body.name;
    if (typeof name !== "string" || !name.trim() || name.trim().length > 100) {
      return errorResponse(response, 400, "VALIDATION_ERROR", "Please check the submitted fields.", {
        name: "Name must contain 1 to 100 characters.",
      });
    }
    const profile = await store.updateProfile(request.profile.id, { name: name.trim() });
    response.json({ data: profile });
  });

  app.post("/api/v1/entries", async (request, response) => {
    const validation = validateEntry(request.body, "create");
    if (!validation.valid) {
      return errorResponse(response, 400, "VALIDATION_ERROR", "Please check the submitted fields.", validation.details);
    }
    const { photoId } = validation.value;
    if (photoId != null && !await store.ownsPhoto(request.profile.id, photoId)) {
      return errorResponse(response, 404, "NOT_FOUND", "Photo not found.");
    }
    validation.value.subtasks = editChecklist(request.body.subtasks === undefined ? [] : request.body.subtasks);
    if (!validation.value.subtasks) return errorResponse(response, 400, "VALIDATION_ERROR", "Invalid checklist.");
    const entry = await store.createEntry(request.profile.id, validation.value);
    response.status(201).json({ data: entry });
  });

  app.get("/api/v1/entries", async (request, response) => {
    const range = validateRange(request.query);
    if (!range.valid) {
      return errorResponse(response, 400, "VALIDATION_ERROR", "Please check the submitted fields.", range.details);
    }
    if (!request.query.from && !request.query.to) {
      const deadlines = await store.listDashboardDeadlines(request.profile.id);
      return response.json({
        data: deadlines.map(({ id, title, dueDate }) => ({ id, title, dueDate })),
      });
    }
    const paging = validatePaging(request.query);
    if (!paging.valid) {
      return errorResponse(response, 400, "VALIDATION_ERROR", "Please check the submitted fields.", paging.details);
    }
    const result = await store.listEntries(request.profile.id, range.value, paging.value);
    response.json({ data: result });
  });

  app.get("/api/v1/planner", async (request, response) => {
    const paging = validatePaging(request.query);
    if (!paging.valid) return errorResponse(response, 400, "VALIDATION_ERROR", "Invalid page.", paging.details);
    const owner = request.profile.id;
    const page = await store.listEntries(owner, {}, paging.value);
    const routines = page.items.filter(item => item.kind === "routine");
    const dates = await store.completedDates(owner, routines.map(item => item.id));
    for (const item of routines) {
      item.completedDates = dates.filter(row => row.entryId === item.id).map(row => row.date);
    }
    if (paging.value.page === 1 && request.query.includeState === "1") {
      page.accountState = await store.accountState(owner);
    }
    response.json({ data: page });
  });

  app.get("/api/v1/entries/:id", async (request, response) => {
    const entry = await store.getEntry(request.profile.id, request.params.id);
    if (!entry) return errorResponse(response, 404, "NOT_FOUND", "Entry not found.");
    response.json({ data: entry });
  });

  app.patch("/api/v1/entries/:id", async (request, response) => {
    const validation = validateEntry(request.body, "patch");
    if (!validation.valid) {
      return errorResponse(response, 400, "VALIDATION_ERROR", "Please check the submitted fields.", validation.details);
    }
    const existing = await store.getEntry(request.profile.id, request.params.id);
    if (!existing) return errorResponse(response, 404, "NOT_FOUND", "Entry not found.");
    if (existing.kind !== "deadline" && validation.value.dueTime !== undefined) {
      return errorResponse(response, 400, "VALIDATION_ERROR", "Only deadlines have a due time.");
    }
    if (validation.value.kind && validation.value.kind !== existing.kind) {
      return errorResponse(response, 400, "VALIDATION_ERROR", "Please check the submitted fields.", {
        kind: "Kind cannot change after creation.",
      });
    }
    const { photoId } = validation.value;
    if (photoId != null && !await store.ownsPhoto(request.profile.id, photoId)) {
      return errorResponse(response, 404, "NOT_FOUND", "Photo not found.");
    }
    if (request.body.subtasks !== undefined) {
      if (request.body.checklistVersion !== existing.checklistVersion) return checklistConflict(response);
      validation.value.subtasks = editChecklist(request.body.subtasks, existing.subtasks);
      if (!validation.value.subtasks) return errorResponse(response, 400, "VALIDATION_ERROR", "Invalid checklist.");
      validation.value.checklistVersion = existing.checklistVersion + 1;
    }
    const entry = await store.updateEntry(request.profile.id, request.params.id, validation.value);
    if (!entry) return checklistConflict(response);
    response.json({ data: entry });
  });

  function checklistConflict(res) {
    return errorResponse(res, 409, "CHECKLIST_CHANGED", "Refresh before editing this checklist.");
  }

  app.put("/api/v1/entries/:id/subtasks/:itemId/completion", async (req, res) => {
    const owner = req.profile.id;
    const entry = await store.getEntry(owner, req.params.id);
    const item = entry?.subtasks.find(row => row.id === req.params.itemId);
    if (!item) return errorResponse(res, 404, "NOT_FOUND", "Subtask not found.");
    const next = setProgress(entry, item, req.body?.isCompleted, req.body?.date);
    if (!next) return errorResponse(res, 400, "VALIDATION_ERROR", "Invalid completion or routine date.");
    const updated = await store.updateEntry(owner, entry.id, {
      subtasks: entry.subtasks.map(row => row === item ? next : row),
      checklistVersion: entry.checklistVersion + 1,
    });
    if (!updated) return checklistConflict(res);
    res.json({ data: updated });
  });

  app.delete("/api/v1/entries/:id", async (request, response) => {
    const deleted = await store.deleteEntry(request.profile.id, request.params.id);
    if (!deleted) return errorResponse(response, 404, "NOT_FOUND", "Entry not found.");
    response.json({ data: { id: request.params.id, deleted: true } });
  });

  app.put("/api/v1/entries/:id/completion", async (request, response) => {
    if (typeof request.body.isCompleted !== "boolean") {
      return errorResponse(response, 400, "VALIDATION_ERROR", "Please check the submitted fields.", {
        isCompleted: "isCompleted must be true or false.",
      });
    }
    const entry = await store.setDeadlineCompletion(request.profile.id, request.params.id, request.body.isCompleted);
    if (!entry) return errorResponse(response, 404, "NOT_FOUND", "Deadline not found.");
    response.json({ data: entry });
  });

  app.get("/api/v1/routine-occurrences", async (request, response) => {
    const range = validateRange(request.query);
    if (!range.valid || !range.value.from || !range.value.to) {
      if (range.valid) {
        range.details = { from: "from is required.", to: "to is required." };
      }
      return errorResponse(response, 400, "VALIDATION_ERROR", "Please check the submitted fields.", range.details);
    }
    const occurrences = await store.listOccurrences(request.profile.id, range.value);
    response.json({ data: { items: occurrences } });
  });

  app.put("/api/v1/routine-occurrences/:id/completion", async (request, response) => {
    if (typeof request.body.isCompleted !== "boolean") {
      return errorResponse(response, 400, "VALIDATION_ERROR", "Please check the submitted fields.", {
        isCompleted: "isCompleted must be true or false.",
      });
    }
    const occurrence = await store.setOccurrenceCompletion(request.profile.id, request.params.id, request.body.isCompleted);
    if (!occurrence) return errorResponse(response, 404, "NOT_FOUND", "Occurrence not found.");
    response.json({ data: occurrence });
  });

  app.get("/api/v1/saved-locations", async (req, res) => {
    res.json({ data: { items: await store.savedLocations(req.profile.id) } });
  });

  app.post("/api/v1/saved-locations", async (req, res) => {
    const { value } = validateLocation(req.body);
    if (!value) return errorResponse(res, 400, "VALIDATION_ERROR", "Check the place name and coordinates.");
    const { name, latitude, longitude } = value;
    await store.saveLocation(req.profile.id, { name, latitude, longitude });
    res.json({ data: { saved: true } });
  });

  app.delete("/api/v1/saved-locations/:id", async (req, res) => {
    if (!await store.removeLocation(req.profile.id, req.params.id)) {
      return errorResponse(res, 404, "NOT_FOUND", "Saved location not found.");
    }
    res.json({ data: { removed: true } });
  });

  app.get("/api/v1/facilities", async (request, response) => {
    const validation = validateFacilitySearch(request.query);
    if (!validation.valid) {
      return errorResponse(response, 400, "VALIDATION_ERROR", "Please check the submitted fields.", validation.details);
    }
    const facilities = await store.listFacilities(validation.value);
    response.json({ data: { items: facilities } });
  });

  const upload = multer({
    storage: multer.memoryStorage(),
    limits: { fileSize: 5 * 1024 * 1024, files: 1 },
  });

  app.post("/api/v1/photos", upload.single("file"), async (request, response) => {
    if (!request.file) {
      return errorResponse(response, 400, "VALIDATION_ERROR", "Please check the submitted fields.", { file: "File is required." });
    }
    const allowed = { "image/jpeg": true, "image/png": true };
    if (!allowed[request.file.mimetype]) {
      return errorResponse(response, 415, "UNSUPPORTED_MEDIA_TYPE", "Only JPEG and PNG photos are supported.");
    }
    const bytes = request.file.buffer;
    const jpeg = bytes.length >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff;
    const png =
      bytes.length >= 8 &&
      bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4e && bytes[3] === 0x47 &&
      bytes[4] === 0x0d && bytes[5] === 0x0a && bytes[6] === 0x1a && bytes[7] === 0x0a;
    if (!jpeg && !png) {
      return errorResponse(response, 415, "UNSUPPORTED_MEDIA_TYPE", "The uploaded content is not a valid JPEG or PNG.");
    }
    const photo = await store.createPhoto(request.profile.id, request.file);
    response.status(201).json({ data: photo });
  });

  app.get("/api/v1/photos/:id", async (request, response) => {
    const photo = await store.getPhoto(request.profile.id, request.params.id);
    if (!photo) return errorResponse(response, 404, "NOT_FOUND", "Photo not found.");
    response.set("Cache-Control", "private, no-store").set("X-Content-Type-Options", "nosniff").type(photo.mimeType).send(photo.data);
  });

  app.delete("/api/v1/photos/:id", async (request, response) => {
    const deleted = await store.deletePhoto(request.profile.id, request.params.id);
    if (!deleted) return errorResponse(response, 404, "NOT_FOUND", "Photo not found.");
    response.json({ data: { id: request.params.id, deleted: true } });
  });

  app.use("/api/v1/admin", async (request, response, next) => {
    if (request.profile.role !== "super_admin") {
      return errorResponse(response, 403, "FORBIDDEN", "Super Admin permission required.");
    }
    next();
  });

  require("./handover").mountHandover(app, store);

  for (const section of ["", "/users", "/tasks"]) {
    app.get("/api/v1/admin/statistics" + section, async (_req, res) => {
      const summary = await store.statistics();
      res.json({ data: section ? summary[section.slice(1)] : summary });
    });
  }

  app.get("/api/v1/admin/users", async (request, response) => {
    const paging = validatePaging(request.query);
    const { status = "all", search = "" } = request.query;
    if (!paging.valid || !["all", "active", "suspended"].includes(status) || typeof search !== "string") {
      return errorResponse(response, 400, "VALIDATION_ERROR", "Invalid user filters or page.");
    }
    const result = await store.listUsers({ ...paging.value, status, search }, request.profile);
    response.json({ data: result });
  });

  app.patch("/api/v1/admin/users/:id/status", async (request, response) => {
    const status = request.body.status;
    if (!["active", "suspended"].includes(status)) {
      return errorResponse(response, 400, "VALIDATION_ERROR", "Please check the submitted fields.", {
        status: "Status must be active or suspended.",
      });
    }
    if (request.params.id === request.profile.id) {
      return errorResponse(response, 403, "FORBIDDEN", "An admin cannot suspend or reactivate their own account.");
    }
    const result = await store.setUserStatus(request.params.id, status, request.profile);
    if (!result) return errorResponse(response, 404, "NOT_FOUND", "Account not found.");
    response.json({ data: result });
  });

  app.get("/api/v1/admin/facilities", async (request, response) => {
    response.json({ data: { items: await store.listAdminFacilities(request.query) } });
  });

  app.post("/api/v1/admin/facilities", async (request, response) => {
    const validation = validateFacility(request.body);
    if (!validation.valid) {
      return errorResponse(response, 400, "VALIDATION_ERROR", "Please check the submitted fields.", validation.details);
    }
    const facility = await store.createFacility(validation.value, request.profile);
    response.status(201).json({ data: facility });
  });

  app.patch("/api/v1/admin/facilities/:id", async (request, response) => {
    const validation = validateFacility(request.body, true);
    if (!validation.valid) {
      return errorResponse(response, 400, "VALIDATION_ERROR", "Please check the submitted fields.", validation.details);
    }
    const facility = await store.updateFacility(request.params.id, validation.value, request.profile);
    if (!facility) return errorResponse(response, 404, "NOT_FOUND", "Facility not found.");
    response.json({ data: facility });
  });

  app.get("/api/v1/admin/actions", async (request, response) => {
    response.json({ data: { items: await store.listActions(request.query) } });
  });

  app.use(handleError);
  return app;
}

function validateRange(query) {
  const datePattern = /^[1-9]\d{3}-\d{2}-\d{2}$/;
  const normalize = (value, isEnd) => {
    if (value === undefined) return null;
    if (typeof value !== "string") return null;
    if (datePattern.test(value)) {
      const date = new Date(`${value}T00:00:00.000Z`);
      if (!Number.isFinite(date.getTime()) || date.toISOString().slice(0, 10) !== value) return null;
      if (isEnd) date.setUTCDate(date.getUTCDate() + 1);
      return date.toISOString();
    }
    const date = new Date(value);
    return Number.isFinite(date.getTime()) ? date.toISOString() : null;
  };
  const from = normalize(query.from, false);
  const to = normalize(query.to, true);
  if ((query.from !== undefined && !from) || (query.to !== undefined && !to)) {
    return { valid: false, details: { range: "from and to must be valid dates or ISO 8601 timestamps." } };
  }
  if (from && to && (to <= from || to - from > 31 * 24 * 60 * 60 * 1000)) {
    return { valid: false, details: { range: "Range must be positive and no longer than 31 days." } };
  }
  return { valid: true, value: { from, to } };
}

function handleError(error, _request, response, _next) {
  if (error.code === "PHOTO_NOT_FOUND") return errorResponse(response, 404, "NOT_FOUND", "Photo not found.");
  if (error instanceof multer.MulterError && error.code === "LIMIT_FILE_SIZE") {
    return errorResponse(response, 413, "UPLOAD_TOO_LARGE", "Photo must not exceed 5 MB.");
  }
  console.error("Planner request failed:", error.code || error.name, error.message);
  if (["ECONNREFUSED", "ECONNRESET", "ER_ACCESS_DENIED_ERROR", "ER_DBACCESS_DENIED_ERROR",
       "ENOTFOUND", "ETIMEDOUT", "PROTOCOL_CONNECTION_LOST",
       "PROTOCOL_ENQUEUE_AFTER_FATAL_ERROR", "ER_NO_SUCH_TABLE", "MYSQL_CONFIG_MISSING"].includes(error.code)) {
    return errorResponse(response, 503, "DATABASE_UNAVAILABLE", "MySQL is unavailable; the request was not saved.");
  }
  if (error.type === "entity.parse.failed") return fail(response, 400, "INVALID_JSON", "Invalid JSON body.");
  if (error.type === "entity.too.large") return fail(response, 413, "BODY_TOO_LARGE", "Request body too large.");
  return errorResponse(response, 500, "INTERNAL_ERROR", "An unexpected server error occurred.");
}

function validateFacility(body, patch = false) {
  const details = {};
  const value = {};
  for (const field of ["name", "latitude", "longitude", "isActive"]) {
    if (body[field] !== undefined) value[field] = body[field];
  }
  if (!patch || body.name !== undefined) {
    if (typeof value.name !== "string" || !value.name.trim() || value.name.trim().length > 150) {
      details.name = "Name must contain 1 to 150 characters.";
    } else value.name = value.name.trim();
  }
  if (!patch || body.latitude !== undefined) {
    if (typeof value.latitude !== "number" || value.latitude < -90 || value.latitude > 90) {
      details.latitude = "Latitude must be between -90 and 90.";
    }
  }
  if (!patch || body.longitude !== undefined) {
    if (typeof value.longitude !== "number" || value.longitude < -180 || value.longitude > 180) {
      details.longitude = "Longitude must be between -180 and 180.";
    }
  }
  if (body.isActive !== undefined && typeof body.isActive !== "boolean") {
    details.isActive = "isActive must be true or false.";
  }
  return Object.keys(details).length ? { valid: false, details } : { valid: true, value };
}

const defaultApp = createApp();
module.exports = defaultApp;
module.exports.createApp = createApp;
