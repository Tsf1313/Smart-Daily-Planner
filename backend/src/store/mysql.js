const { randomUUID } = require("node:crypto");
const { photoBucket } = require("./bucket");
const fs = require("node:fs/promises");
const path = require("node:path");
const mysql = require("mysql2/promise");

const { databaseOptions } = require("../database");

const entryColumns = `
  id, subtasks, checklist_version AS checklistVersion, owner_id AS ownerId, kind, title, category, priority, description, time_zone AS timeZone,
  reminder_minutes AS reminderMinutes, location_facility_id AS locationFacilityId,
  location_name AS locationName, latitude, longitude, photo_id AS photoId,
  DATE_FORMAT(completed_at, '%Y-%m-%dT%H:%i:%s.%fZ') AS completedAt,
  DATE_FORMAT(due_at, '%Y-%m-%dT%H:%i:%s.000Z') AS dueAt,
  TIME_FORMAT(due_time, '%H:%i') AS dueTime, DATE_FORMAT(due_at, '%Y-%m-%d') AS dueDate, is_completed AS isCompleted,
  DATE_FORMAT(start_date, '%Y-%m-%d') AS startDate,
  TIME_FORMAT(start_time, '%H:%i') AS startTime,
  TIME_FORMAT(end_time, '%H:%i') AS endTime,
  repeat_type AS repeatType, weekdays, DATE_FORMAT(repeat_until, '%Y-%m-%d') AS repeatUntil,
  DATE_FORMAT(created_at, '%Y-%m-%dT%H:%i:%s.000Z') AS createdAt,
  DATE_FORMAT(updated_at, '%Y-%m-%dT%H:%i:%s.000Z') AS updatedAt`;

function createPoolFromEnvironment() {
  return mysql.createPool(databaseOptions());
}

function mapProfile(row) {
  return {
    id: row.id,
    firebaseUid: row.firebaseUid,
    name: row.name,
    email: row.email,
    role: row.role,
    status: row.status,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  };
}

function mapEntry(row) {
  const entry = {
    id: row.id,
    ownerId: row.ownerId,
    kind: row.kind,
    subtasks: typeof row.subtasks === "string" ? JSON.parse(row.subtasks) : row.subtasks ?? [],
    checklistVersion: row.checklistVersion,
    title: row.title,
    category: row.category,
    priority: row.priority,
    description: row.description,
    timeZone: row.timeZone,
    reminderMinutes: row.reminderMinutes === null ? null : Number(row.reminderMinutes),
    location: row.locationName === null ? null : {
      facilityId: row.locationFacilityId,
      name: row.locationName,
      latitude: row.latitude === null ? null : Number(row.latitude),
      longitude: row.longitude === null ? null : Number(row.longitude),
    },
    photoId: row.photoId,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  };
  if (row.kind === "deadline") {
    entry.dueAt = row.dueAt;
    entry.dueDate = row.dueDate;
    entry.dueTime = row.dueTime;
    entry.isCompleted = Boolean(row.isCompleted);
    entry.completedAt = row.completedAt;
  } else {
    entry.startDate = row.startDate;
    entry.startTime = row.startTime;
    entry.endTime = row.endTime;
    entry.repeat = row.repeatType;
    entry.weekdays = typeof row.weekdays === "string" ? JSON.parse(row.weekdays) : row.weekdays;
    entry.repeatUntil = row.repeatUntil;
  }
  return entry;
}

function dateTime(date, time) {
  return new Date(`${date}T${time}:00+08:00`);
}

function malaysiaToday() {
  return new Date(Date.now() + 8 * 60 * 60 * 1000).toISOString().slice(0, 10);
}

class MysqlStore {
  constructor(pool = createPoolFromEnvironment(), bucket = photoBucket()) {
    this.bucket = bucket;
    this.pool = pool;
    this.photoDirectory = path.resolve(process.env.PHOTO_STORAGE_DIR || "./storage/photos");
    this.pool.on("connection", (connection) => {
      connection.query("SET time_zone = '+00:00'", (error) => {
        if (error) connection.destroy();
      });
    });
  }

  async ping() {
    await this.pool.query("SELECT 1");
  }

  async close() {
    await this.pool.end();
  }

  async accountState(owner) {
    const [settings] = await this.pool.execute(
      "SELECT * FROM user_preferences WHERE user_id = ?", [owner]);
    const p = settings[0];
    const [alerts] = await this.pool.execute(
      `SELECT CONCAT(notification_type, ':', entry_id, ':',
         DATE_FORMAT(scheduled_at,'%Y-%m-%dT%H:%i')) AS alertKey, is_dismissed AS dismissed
       FROM notification_history WHERE user_id = ?`, [owner]);
    return {
      preferences: p ? { enabled: Boolean(p.notifications_enabled),
        minutes: p.default_reminder_minutes, monday: Boolean(p.week_starts_monday) } : null,
      alerts: alerts.map(row => ({ key: row.alertKey, dismissed: Boolean(row.dismissed) })),
    };
  }

  async savePreferences(owner, p) {
    await this.pool.execute(
      `INSERT INTO user_preferences (user_id, notifications_enabled, default_reminder_minutes, week_starts_monday)
       VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE notifications_enabled = ?,
       default_reminder_minutes = ?, week_starts_monday = ?`,
      [owner, p.enabled, p.minutes, p.monday, p.enabled, p.minutes, p.monday]);
  }

  async markAlerts(owner, alerts, dismiss) {
    const ids = [...new Set(alerts.map(a => a.id))];
    const [rows] = await this.pool.query(
      "SELECT id FROM entries WHERE owner_id = ? AND id IN (?)", [owner, ids]);
    if (rows.length !== ids.length) return false;
    const values = alerts.map(a => [owner, a.id, a.type, a.at, dismiss]);
    await this.pool.query(
      `INSERT INTO notification_history (user_id, entry_id, notification_type, scheduled_at, is_dismissed)
       VALUES ? ON DUPLICATE KEY UPDATE is_dismissed = is_dismissed OR ?`, [values, dismiss]);
    return true;
  }

  async statistics() {
    const [[users]] = await this.pool.query(
      "SELECT COUNT(*) AS total, COUNT(IF(status='active',1,NULL)) AS active FROM users WHERE role='student'");
    users.suspended = users.total - users.active;
    const [[facilities]] = await this.pool.query(
      "SELECT COUNT(*) AS total, COUNT(IF(is_active,1,NULL)) AS active FROM facilities");
    const [[tasks]] = await this.pool.query(
      `SELECT COUNT(*) AS total, COUNT(IF(kind='routine',1,NULL)) AS routines FROM entries`);
    tasks.deadlines = tasks.total - tasks.routines;
    // Count scheduled work for today separately from the number of saved definitions.
    const [[today]] = await this.pool.query(
      `SELECT COUNT(IF(done,1,NULL)) AS completed, COUNT(IF(NOT done,1,NULL)) AS pending
       FROM (
         SELECT is_completed AS done FROM entries WHERE kind='deadline'
           AND DATE(due_at)=DATE(UTC_TIMESTAMP()+INTERVAL 8 HOUR)
           AND (is_completed OR due_time IS NULL OR due_time >= TIME(UTC_TIMESTAMP()+INTERVAL 8 HOUR))
         UNION ALL
         SELECT is_completed FROM routine_occurrences
         WHERE occurrence_date=DATE(UTC_TIMESTAMP()+INTERVAL 8 HOUR)
           AND (is_completed OR end_at >= UTC_TIMESTAMP())
       ) scheduled`);
    tasks.today = today;
    return { users, facilities, tasks };
  }

  async getOrCreateProfile(claims) {
    const id = randomUUID();
    await this.pool.execute(
      `INSERT INTO users (id, firebase_uid, name, email) VALUES (?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE name = VALUES(name), email = VALUES(email)`,
      [id, claims.firebaseUid, claims.name || "Student", claims.email || ""],
    );
    const [rows] = await this.pool.execute(
      `SELECT id, firebase_uid AS firebaseUid, name, email, role, status,
              DATE_FORMAT(created_at, '%Y-%m-%dT%H:%i:%s.000Z') AS createdAt,
              DATE_FORMAT(updated_at, '%Y-%m-%dT%H:%i:%s.000Z') AS updatedAt
       FROM users WHERE firebase_uid = ?`,
      [claims.firebaseUid],
    );
    return mapProfile(rows[0]);
  }

  async updateProfile(id, fields) {
    await this.pool.execute("UPDATE users SET name = ? WHERE id = ?", [fields.name, id]);
    const [rows] = await this.pool.execute(
      `SELECT id, firebase_uid AS firebaseUid, name, email, role, status,
              DATE_FORMAT(created_at, '%Y-%m-%dT%H:%i:%s.000Z') AS createdAt,
              DATE_FORMAT(updated_at, '%Y-%m-%dT%H:%i:%s.000Z') AS updatedAt
       FROM users WHERE id = ?`,
      [id],
    );
    return mapProfile(rows[0]);
  }

  // Serialize attachment changes per owner, including the final reference check.
  async withPhotoLock(ownerId, work) {
    const db = await this.pool.getConnection();
    try {
      await db.beginTransaction();
      await db.execute("SELECT id FROM users WHERE id=? FOR UPDATE", [ownerId]);
      const result = await work(db);
      await db.commit();
      return result;
    } catch (error) {
      await db.rollback();
      throw error;
    } finally {
      db.release();
    }
  }

  async writeAttachment(ownerId, entryId, nextPhoto, sql, params) {
    let previous;
    const result = await this.withPhotoLock(ownerId, async db => {
      if (nextPhoto != null) {
        const [photos] = await db.execute(
          "SELECT id FROM photos WHERE owner_id=? AND id=?", [ownerId, nextPhoto]);
        if (!photos.length) throw Object.assign(new Error("Photo not found"), { code: "PHOTO_NOT_FOUND" });
      }
      if (entryId) {
        const [rows] = await db.execute(
          "SELECT photo_id FROM entries WHERE owner_id=? AND id=? FOR UPDATE", [ownerId, entryId]);
        previous = rows[0]?.photo_id;
      }
      const [change] = await db.execute(sql, params);
      return change;
    });
    // The edit is committed. Storage trouble must not report a failed task edit.
    if (result.affectedRows && previous && previous !== nextPhoto) {
      await this.cleanupPhoto(ownerId, previous);
    }
    return result;
  }

  async cleanupPhoto(ownerId, id, attempt = 0) {
    try {
      await this.deletePhoto(ownerId, id);
    } catch {
      if (attempt >= 3) {
        console.warn("Detached photo cleanup failed after retries");
        return;
      }
      setTimeout(() => this.cleanupPhoto(ownerId, id, attempt + 1), 5000 * 2 ** attempt).unref();
    }
  }

  async createEntry(ownerId, value) {
    const id = randomUUID();
    const dueAt = value.dueAt ? new Date(value.dueAt) : null;
    const location = value.location || null;
    await this.writeAttachment(ownerId, null, value.photoId,
      `INSERT INTO entries (
        id, owner_id, kind, title, category, priority, description, time_zone, reminder_minutes,
        location_facility_id, location_name, latitude, longitude, photo_id,
        due_at, is_completed, start_date, start_time, end_time, repeat_type, weekdays, repeat_until, subtasks, due_time
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        id, ownerId, value.kind, value.title, value.category ?? "Study", value.priority ?? "medium", value.description || null,
        value.timeZone || "Asia/Kuala_Lumpur", value.reminderMinutes ?? null,
        location?.facilityId ?? null, location?.name ?? null, location?.latitude ?? null,
        location?.longitude ?? null, value.photoId ?? null, dueAt,
        value.kind === "deadline" ? false : null, value.startDate || null,
        value.startTime || null, value.endTime || null, value.repeat || null,
        value.weekdays ? JSON.stringify(value.weekdays) : null, value.repeatUntil || null, JSON.stringify(value.subtasks ?? []), value.dueTime ?? null,
      ],
    );
    const entry = await this.getEntry(ownerId, id);
    if (entry.kind === "routine") await this.generateOccurrences(entry);
    return entry;
  }

  async getEntry(ownerId, id) {
    const [rows] = await this.pool.execute(
      `SELECT ${entryColumns} FROM entries WHERE owner_id = ? AND id = ?`,
      [ownerId, id],
    );
    return rows.length ? mapEntry(rows[0]) : null;
  }

  async listDashboardDeadlines(ownerId) {
    const [rows] = await this.pool.execute(
      `SELECT id, title, dueDate FROM (
         SELECT e.id, e.title, DATE_FORMAT(e.due_at, '%Y-%m-%d') AS dueDate
         FROM entries e WHERE e.owner_id = ? AND e.kind = 'deadline'
         UNION ALL
         SELECT legacy.id, legacy.title COLLATE utf8mb4_unicode_ci AS title,
                DATE_FORMAT(legacy.due_date, '%Y-%m-%d') AS dueDate
         FROM planner_deadlines legacy
         JOIN users u ON legacy.owner_uid = CAST(u.firebase_uid AS BINARY)
         WHERE u.id = ?
       ) deadlines
       ORDER BY dueDate, id`,
      [ownerId, ownerId],
    );
    return rows;
  }

  async completedDates(ownerId, ids) {
    if (!ids.length) return [];
    const [rows] = await this.pool.query(
      `SELECT o.entry_id AS entryId, DATE_FORMAT(o.occurrence_date, '%Y-%m-%d') AS date
       FROM routine_occurrences o JOIN entries e ON e.id = o.entry_id
       WHERE e.owner_id = ? AND o.is_completed = 1 AND o.entry_id IN (?)`,
      [ownerId, ids],
    );
    return rows;
  }

  async listEntries(ownerId, range, paging) {
    const deadlineConditions = ["kind = 'deadline'"];
    const routineConditions = ["kind = 'routine'"];
    const deadlineParams = [];
    const routineParams = [];
    if (range.from) {
      deadlineConditions.push("due_at >= ?");
      routineConditions.push("(repeat_until IS NULL OR repeat_until >= DATE(?))");
      deadlineParams.push(range.from);
      routineParams.push(range.from.slice(0, 10));
    }
    if (range.to) {
      deadlineConditions.push("due_at < ?");
      routineConditions.push("start_date < DATE(?)");
      deadlineParams.push(range.to);
      routineParams.push(range.to.slice(0, 10));
    }
    const where = `owner_id = ? AND ((${deadlineConditions.join(" AND ")}) OR (${routineConditions.join(" AND ")}))`;
    const params = [ownerId, ...deadlineParams, ...routineParams];
    const [countRows] = await this.pool.execute(
      `SELECT COUNT(*) AS total FROM entries WHERE ${where}`,
      params,
    );
    const [rows] = await this.pool.query(
      `SELECT ${entryColumns} FROM entries WHERE ${where}
       ORDER BY COALESCE(due_at, start_date), id LIMIT ? OFFSET ?`,
      [...params, paging.pageSize, (paging.page - 1) * paging.pageSize],
    );
    return {
      items: rows.map(mapEntry),
      page: paging.page,
      pageSize: paging.pageSize,
      total: Number(countRows[0].total),
    };
  }

  async updateEntry(ownerId, id, fields) {
    const columns = {
      title: "title",
      category: "category",
      priority: "priority",
      description: "description",
      timeZone: "time_zone",
      reminderMinutes: "reminder_minutes",
      photoId: "photo_id",
      dueAt: "due_at",
      dueTime: "due_time",
      startDate: "start_date",
      startTime: "start_time",
      endTime: "end_time",
      repeat: "repeat_type",
      weekdays: "weekdays",
      repeatUntil: "repeat_until",
    };
    const sets = [];
    const params = [];
    for (const [field, column] of Object.entries(columns)) {
      if (fields[field] === undefined || (field === "dueAt" && fields.dueDate !== undefined)) continue;
      sets.push(`${column} = ?`);
      if (field === "dueAt") params.push(new Date(fields[field]));
      else params.push(field === "weekdays" && fields[field] !== null ? JSON.stringify(fields[field]) : fields[field]);
    }
    if (fields.dueDate !== undefined) {
      sets.push("due_at = ?");
      params.push(new Date(`${fields.dueDate}T00:00:00.000Z`));
    }
    if (fields.location !== undefined) {
      const location = fields.location;
      sets.push("location_facility_id = ?", "location_name = ?", "latitude = ?", "longitude = ?");
      params.push(location?.facilityId ?? null, location?.name ?? null, location?.latitude ?? null, location?.longitude ?? null);
    }
    if (fields.subtasks) {
      sets.push("subtasks = ?", "checklist_version = checklist_version + 1");
      params.push(JSON.stringify(fields.subtasks));
    }
    if (sets.length) {
      params.push(ownerId, id);
      if (fields.subtasks) params.push(fields.checklistVersion - 1);
      const result = await this.writeAttachment(ownerId, fields.photoId === undefined ? null : id, fields.photoId,
        `UPDATE entries SET ${sets.join(", ")}, updated_at = CURRENT_TIMESTAMP(3) WHERE owner_id = ? AND id = ?${fields.subtasks ? " AND checklist_version = ?" : ""}`,
        params,
      );
      if (fields.subtasks && !result.affectedRows) return null;
    }
    const entry = await this.getEntry(ownerId, id);
    if (entry?.kind === "routine" && Object.keys(fields).some(key => !["subtasks", "checklistVersion"].includes(key))) await this.generateOccurrences(entry, malaysiaToday());
    return entry;
  }

  async deleteEntry(ownerId, id) {
    const result = await this.writeAttachment(ownerId, id, null,
      "DELETE FROM entries WHERE owner_id = ? AND id = ?", [ownerId, id]);
    return result.affectedRows > 0;
  }

  async setDeadlineCompletion(ownerId, id, isCompleted) {
    await this.pool.execute(
      "UPDATE entries SET completed_at = IF(?, IF(is_completed, completed_at, UTC_TIMESTAMP(3)), NULL), is_completed = ? WHERE owner_id = ? AND id = ? AND kind = 'deadline'",
      [isCompleted, isCompleted, ownerId, id],
    );
    const entry = await this.getEntry(ownerId, id);
    return entry?.kind === "deadline" ? entry : null;
  }

  async generateOccurrences(entry, fromDate = entry.startDate) {
    if (entry.kind !== "routine") return;
    const from = fromDate > entry.startDate ? fromDate : entry.startDate;
    const until = entry.repeatUntil || (() => {
      const date = new Date(`${entry.startDate}T00:00:00.000Z`);
      date.setUTCDate(date.getUTCDate() + 366);
      return date.toISOString().slice(0, 10);
    })();
    const dates = [];
    for (let date = from; date <= until; ) {
      const weekday = (new Date(`${date}T00:00:00.000Z`).getUTCDay() + 6) % 7 + 1;
      const matches = entry.repeat === "none" ? date === entry.startDate
        : entry.repeat === "daily" || (entry.repeat === "weekly" && entry.weekdays.includes(weekday));
      if (matches) {
        dates.push(date);
        await this.pool.execute(
          `INSERT INTO routine_occurrences (id, entry_id, occurrence_date, start_at, end_at)
           VALUES (?, ?, ?, ?, ?)
           ON DUPLICATE KEY UPDATE
             start_at = IF(is_completed, start_at, VALUES(start_at)),
             end_at = IF(is_completed, end_at, VALUES(end_at))`,
          [
            randomUUID(), entry.id, date,
            dateTime(date, entry.startTime), dateTime(date, entry.endTime),
          ],
        );
      }
      const next = new Date(`${date}T00:00:00.000Z`);
      next.setUTCDate(next.getUTCDate() + 1);
      date = next.toISOString().slice(0, 10);
    }
    const staleParams = [entry.id, malaysiaToday()];
    const staleDates = dates.length
      ? ` AND occurrence_date NOT IN (${dates.map(() => "?").join(", ")})`
      : "";
    staleParams.push(...dates);
    await this.pool.execute(
      `DELETE FROM routine_occurrences
       WHERE entry_id = ? AND occurrence_date >= ? AND is_completed = FALSE${staleDates}`,
      staleParams,
    );
  }

  async listOccurrences(ownerId, range) {
    const [entries] = await this.pool.execute(
      `SELECT ${entryColumns} FROM entries WHERE owner_id = ? AND kind = 'routine'`,
      [ownerId],
    );
    for (const row of entries) await this.generateOccurrences(mapEntry(row), malaysiaToday());
    const [rows] = await this.pool.execute(
      `SELECT o.id, o.entry_id AS entryId,
              DATE_FORMAT(o.occurrence_date, '%Y-%m-%d') AS date,
              DATE_FORMAT(o.start_at, '%Y-%m-%dT%H:%i:%s.000Z') AS startAt,
              DATE_FORMAT(o.end_at, '%Y-%m-%dT%H:%i:%s.000Z') AS endAt,
              DATE_FORMAT(o.completed_at, '%Y-%m-%dT%H:%i:%s.%fZ') AS completedAt, o.is_completed AS isCompleted
       FROM routine_occurrences o
       JOIN entries e ON e.id = o.entry_id
       WHERE e.owner_id = ? AND o.occurrence_date >= DATE(?) AND o.occurrence_date < DATE(?)
       ORDER BY o.start_at`,
      [ownerId, range.from.slice(0, 10), range.to.slice(0, 10)],
    );
    return rows.map((row) => ({ ...row, isCompleted: Boolean(row.isCompleted) }));
  }

  async setOccurrenceCompletion(ownerId, id, isCompleted) {
    await this.pool.execute(
      `UPDATE routine_occurrences o JOIN entries e ON e.id = o.entry_id
       SET o.completed_at = IF(?, IF(o.is_completed, o.completed_at, UTC_TIMESTAMP(3)), NULL), o.is_completed = ? WHERE o.id = ? AND e.owner_id = ?`,
      [isCompleted, isCompleted, id, ownerId],
    );
    const [rows] = await this.pool.execute(
      `SELECT o.id, o.entry_id AS entryId,
              DATE_FORMAT(o.occurrence_date, '%Y-%m-%d') AS date,
              DATE_FORMAT(o.start_at, '%Y-%m-%dT%H:%i:%s.000Z') AS startAt,
              DATE_FORMAT(o.end_at, '%Y-%m-%dT%H:%i:%s.000Z') AS endAt,
              DATE_FORMAT(o.completed_at, '%Y-%m-%dT%H:%i:%s.%fZ') AS completedAt, o.is_completed AS isCompleted
       FROM routine_occurrences o JOIN entries e ON e.id = o.entry_id
       WHERE o.id = ? AND e.owner_id = ?`,
      [id, ownerId],
    );
    return rows.length ? { ...rows[0], isCompleted: Boolean(rows[0].isCompleted) } : null;
  }

  async savedLocations(owner) {
    const [rows] = await this.pool.execute(
      "SELECT id, name, latitude, longitude FROM saved_locations WHERE owner_id = ? ORDER BY name, id", [owner]);
    return rows.map(row => ({ ...row, latitude: Number(row.latitude), longitude: Number(row.longitude) }));
  }

  async saveLocation(owner, pin) {
    await this.pool.execute(
      `INSERT INTO saved_locations (id, owner_id, name, latitude, longitude)
       VALUES (?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE name = ?`,
      [randomUUID(), owner, pin.name, pin.latitude, pin.longitude, pin.name]);
  }

  async removeLocation(owner, id) {
    const [result] = await this.pool.execute(
      "DELETE FROM saved_locations WHERE owner_id = ? AND id = ?", [owner, id]);
    return result.affectedRows > 0;
  }

  async listFacilities(query) {
    const latitude = Number(query.latitude);
    const longitude = Number(query.longitude);
    const radius = query.radiusMeters === undefined ? 5000 : Number(query.radiusMeters);
    const [rows] = await this.pool.execute(
      "SELECT id, name, latitude, longitude FROM facilities WHERE is_active = TRUE",
    );
    return rows.map((item) => ({
      facilityId: item.id,
      name: item.name,
      latitude: Number(item.latitude),
      longitude: Number(item.longitude),
      distanceMeters: Math.round(this.haversine(latitude, longitude, item)),
    })).filter((item) => item.distanceMeters <= radius)
      .sort((a, b) => a.distanceMeters - b.distanceMeters);
  }

  avatarPath(ownerId) {
    const key = Buffer.from(String(ownerId)).toString("hex");
    return this.bucket ? "avatars/" + key + ".png" : path.join(this.photoDirectory, "avatars", key + ".png");
  }

  async getAvatar(ownerId) {
    if (this.bucket) return this.bucket.read(this.avatarPath(ownerId));
    try {
      return await fs.readFile(this.avatarPath(ownerId));
    } catch (error) {
      if (error.code === "ENOENT") return null;
      throw error;
    }
  }

  async setAvatar(ownerId, bytes) {
    const file = this.avatarPath(ownerId);
    if (this.bucket) return bytes ? this.bucket.write(file, bytes, "image/png") : this.bucket.remove(file);
    if (!bytes) return fs.rm(file, { force: true });
    await fs.mkdir(path.dirname(file), { recursive: true });
    const temp = file + "." + randomUUID();
    try {
      await fs.writeFile(temp, bytes, { flag: "wx", mode: 0o600 });
      await fs.rename(temp, file);
    } finally {
      await fs.rm(temp, { force: true });
    }
  }

  async createPhoto(ownerId, file) {
    const id = randomUUID();
    const extension = file.mimetype === "image/png" ? ".png" : ".jpg";
    const storagePath = this.bucket
      ? `tasks/${ownerId}/${id}${extension}`
      : path.join(this.photoDirectory, id + extension);
    if (this.bucket) {
      await this.bucket.write(storagePath, file.buffer, file.mimetype);
    } else {
      await fs.mkdir(this.photoDirectory, { recursive: true });
      await fs.writeFile(storagePath, file.buffer, { flag: "wx" });
    }
    try {
      await this.pool.execute(
        "INSERT INTO photos (id, owner_id, mime_type, storage_path, size_bytes) VALUES (?, ?, ?, ?, ?)",
        [id, ownerId, file.mimetype, storagePath, file.size],
      );
    } catch (error) {
      if (this.bucket) await this.bucket.remove(storagePath);
      else await fs.unlink(storagePath);
      throw error;
    }
    return { id, mimeType: file.mimetype, sizeBytes: file.size, createdAt: new Date().toISOString() };
  }

  async ownsPhoto(ownerId, id) {
    const [rows] = await this.pool.execute(
      "SELECT id FROM photos WHERE owner_id = ? AND id = ? LIMIT 1", [ownerId, id],
    );
    return rows.length > 0;
  }

  async getPhoto(ownerId, id) {
    const [rows] = await this.pool.execute(
      "SELECT mime_type AS mimeType, storage_path AS storagePath, size_bytes AS sizeBytes, created_at AS createdAt FROM photos WHERE owner_id = ? AND id = ?",
      [ownerId, id],
    );
    if (!rows.length) return null;
    const key = rows[0].storagePath;
    if (this.bucket && !key.startsWith(`tasks/${ownerId}/`)) return null;
    const data = this.bucket ? await this.bucket.read(key) : await fs.readFile(key);
    return data ? { ...rows[0], data } : null;
  }

  async deletePhoto(ownerId, id) {
    return this.withPhotoLock(ownerId, async db => {
      const [entries] = await db.execute(
        "SELECT id FROM entries WHERE owner_id = ? AND photo_id = ? LIMIT 1",
        [ownerId, id],
      );
      if (entries.length) return false;
      const [rows] = await db.execute(
        "SELECT storage_path AS storagePath FROM photos WHERE owner_id = ? AND id = ?",
        [ownerId, id],
      );
      if (!rows.length) return false;
      const key = rows[0].storagePath;
      if (this.bucket) {
        if (!key.startsWith(`tasks/${ownerId}/`)) return false;
        await this.bucket.remove(key);
      } else await fs.rm(key, { force: true });
      await db.execute("DELETE FROM photos WHERE owner_id = ? AND id = ?", [ownerId, id]);
      return true;
    });
  }

  async listUsers(query) {
    const page = Number(query.page || 1);
    const pageSize = Number(query.pageSize || 20);
    const search = String(query.search || "");
    const status = query.status || "all";
    const where = "(LOCATE(?, name) OR LOCATE(?, email) OR ? = '') AND (? = 'all' OR status = ?)";
    const params = [search, search, search, status, status];
    const [countRows] = await this.pool.execute(
      `SELECT COUNT(*) AS total FROM users WHERE ${where}`, params,
    );
    const [rows] = await this.pool.query(
      `SELECT id, firebase_uid AS firebaseUid, name, email, role, status,
              DATE_FORMAT(created_at, '%Y-%m-%dT%H:%i:%s.000Z') AS createdAt,
              DATE_FORMAT(updated_at, '%Y-%m-%dT%H:%i:%s.000Z') AS updatedAt
       FROM users WHERE ${where} ORDER BY name, id LIMIT ? OFFSET ?`,
      [...params, pageSize, (page - 1) * pageSize],
    );
    return { items: rows.map(mapProfile), page, pageSize, total: Number(countRows[0].total) };
  }

  async handoverFor(id, incoming) {
    const [rows] = await this.pool.execute(
      `SELECT h.invitation_id AS id, DATE_FORMAT(h.expires_at, '%Y-%m-%dT%H:%i:%s.000Z') AS expiresAt,
              a.email AS adminEmail, r.email AS recipientEmail
       FROM admin_handovers h JOIN users a ON a.id=h.admin_id JOIN users r ON r.id=h.recipient_id
       WHERE h.${incoming ? "recipient_id" : "admin_id"}=? AND h.expires_at>UTC_TIMESTAMP(3)
       ORDER BY h.expires_at DESC`, [id]);
    return rows;
  }

  async changeHandover(operation, actorId, target) {
    const db = await this.pool.getConnection();
    try {
      await db.beginTransaction();
      const result = await this.applyHandover(db, operation, actorId, target);
      if (!result) await db.rollback();
      else await db.commit();
      return result;
    } catch (error) {
      await db.rollback();
      throw error;
    } finally {
      db.release();
    }
  }

  async applyHandover(db, operation, actorId, target) {
    let owner = actorId, recipient = target;
    if (operation !== "invite") {
      const [offers] = await db.execute(
        "SELECT admin_id, recipient_id FROM admin_handovers WHERE invitation_id=?", [target]);
      if (!offers.length) return null;
      owner = offers[0].admin_id;
      recipient = offers[0].recipient_id;
      if (actorId !== (operation === "accept" ? recipient : owner)) return null;
    }
    // Serialize on the two accounts first, then recheck the exact invitation.
    const [people] = await db.execute(
      "SELECT id, role, status, email FROM users WHERE id IN (?,?) ORDER BY id FOR UPDATE",
      [owner, recipient]);
    const admin = people.find(u => u.id === owner);
    const student = people.find(u => u.id === recipient);
    if (admin?.role !== "super_admin" || admin.status !== "active" || owner === recipient) return null;
    if (operation !== "cancel" &&
        (student?.role !== "student" || student.status !== "active" || !student.email)) return null;

    if (operation === "invite") {
      await db.execute("DELETE FROM admin_handovers WHERE admin_id=? AND expires_at<=UTC_TIMESTAMP(3)", [owner]);
      const [pending] = await db.execute("SELECT admin_id FROM admin_handovers WHERE admin_id=? FOR UPDATE", [owner]);
      if (pending.length) return null;
      await db.execute(
        "INSERT INTO admin_handovers (admin_id, recipient_id, invitation_id, expires_at) VALUES (?,?,?,UTC_TIMESTAMP(3)+INTERVAL 1 DAY)",
        [owner, recipient, randomUUID()]);
    } else {
      const [removed] = await db.execute(
        "DELETE FROM admin_handovers WHERE admin_id=? AND recipient_id=? AND invitation_id=? AND expires_at>UTC_TIMESTAMP(3)",
        [owner, recipient, target]);
      if (removed.affectedRows !== 1) return null;
      if (operation === "accept") {
        const [changed] = await db.execute(
          "UPDATE users SET role=IF(id=?, 'super_admin', 'student') WHERE id IN (?,?)",
          [recipient, owner, recipient]);
        if (changed.affectedRows !== 2) return null;
        await db.execute("DELETE FROM admin_handovers WHERE recipient_id IN (?,?)", [owner, recipient]);
      }
    }
    const action = { invite: "INVITE_ADMIN", cancel: "CANCEL_HANDOVER", accept: "TRANSFER_ADMIN" }[operation];
    await db.execute(
      "INSERT INTO admin_actions (id, acting_admin_id, target_type, target_id, action) VALUES (?,?,'user',?,?)",
      [randomUUID(), owner, recipient, action]);
    return { action };
  }

  async setUserStatus(id, status, actingProfile) {
    const [result] = await this.pool.execute(
      "UPDATE users SET status = ? WHERE id = ? AND role = 'student'",
      [status, id],
    );
    if (!result.affectedRows) return null;
    const action = status === "suspended" ? "SUSPEND_USER" : "REACTIVATE_USER";
    await this.recordAction(actingProfile, "user", id, action);
    const [rows] = await this.pool.execute(
      `SELECT id, firebase_uid AS firebaseUid, name, email, role, status,
              DATE_FORMAT(created_at, '%Y-%m-%dT%H:%i:%s.000Z') AS createdAt,
              DATE_FORMAT(updated_at, '%Y-%m-%dT%H:%i:%s.000Z') AS updatedAt
       FROM users WHERE id = ?`,
      [id],
    );
    return mapProfile(rows[0]);
  }

  async listAdminFacilities(query) {
    const conditions = [];
    const params = [];
    if (query.active === "true") conditions.push("is_active = TRUE");
    if (query.active === "false") conditions.push("is_active = FALSE");
    const [rows] = await this.pool.execute(
      `SELECT id, name, latitude, longitude, is_active AS isActive, is_sample AS isSample,
              DATE_FORMAT(created_at, '%Y-%m-%dT%H:%i:%s.000Z') AS createdAt,
              DATE_FORMAT(updated_at, '%Y-%m-%dT%H:%i:%s.000Z') AS updatedAt
       FROM facilities ${conditions.length ? `WHERE ${conditions.join(" AND ")}` : ""}
       ORDER BY name`,
      params,
    );
    return rows.map((row) => ({
      ...row,
      latitude: Number(row.latitude),
      longitude: Number(row.longitude),
      isActive: Boolean(row.isActive),
      isSample: Boolean(row.isSample),
    }));
  }

  async createFacility(fields, actingProfile) {
    const id = randomUUID();
    await this.pool.execute(
      "INSERT INTO facilities (id, name, latitude, longitude, is_active, is_sample) VALUES (?, ?, ?, ?, ?, FALSE)",
      [id, fields.name, fields.latitude, fields.longitude, fields.isActive ?? true],
    );
    await this.recordAction(actingProfile, "facility", id, "CREATE_FACILITY");
    return (await this.listAdminFacilities({})).find((item) => item.id === id);
  }

  async updateFacility(id, fields, actingProfile) {
    const updates = [];
    const values = [];
    for (const field of ["name", "latitude", "longitude", "isActive"]) {
      if (fields[field] !== undefined) {
        updates.push(`${field === "isActive" ? "is_active" : field} = ?`);
        values.push(fields[field]);
      }
    }
    if (updates.length) {
      values.push(id);
      await this.pool.execute(`UPDATE facilities SET ${updates.join(", ")} WHERE id = ?`, values);
    }
    const facility = (await this.listAdminFacilities({})).find((item) => item.id === id);
    if (facility) {
      await this.recordAction(actingProfile, "facility", id, fields.isActive === false ? "DEACTIVATE_FACILITY" : "UPDATE_FACILITY");
    }
    return facility || null;
  }

  async listActions(query) {
    const where = query.targetId ? "WHERE target_id = ?" : "";
    const [rows] = await this.pool.execute(
      `SELECT a.id, acting_admin_id AS actingAdminId, target_type AS targetType,
              actor.name AS actingAdminName, COALESCE(student.name, f.name) AS targetName,
              target_id AS targetId, action,
              DATE_FORMAT(a.created_at, '%Y-%m-%dT%H:%i:%s.000Z') AS timestamp
       FROM admin_actions a
       LEFT JOIN users actor ON actor.id = a.acting_admin_id
       LEFT JOIN users student ON a.target_type = 'user' AND student.id = a.target_id
       LEFT JOIN facilities f ON a.target_type = 'facility' AND f.id = a.target_id
       ${where} ORDER BY a.created_at DESC, a.id`,
      query.targetId ? [query.targetId] : [],
    );
    return rows;
  }

  async recordAction(actingProfile, targetType, targetId, action) {
    await this.pool.execute(
      "INSERT INTO admin_actions (id, acting_admin_id, target_type, target_id, action) VALUES (?, ?, ?, ?, ?)",
      [randomUUID(), actingProfile.id, targetType, targetId, action],
    );
  }

  haversine(latitude, longitude, facility) {
    const toRadians = (degrees) => degrees * Math.PI / 180;
    const dLat = toRadians(Number(facility.latitude) - latitude);
    const dLon = toRadians(Number(facility.longitude) - longitude);
    const a = Math.sin(dLat / 2) ** 2 +
      Math.cos(toRadians(latitude)) * Math.cos(toRadians(Number(facility.latitude))) * Math.sin(dLon / 2) ** 2;
    return 6371000 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  }
}

module.exports = { MysqlStore, createPoolFromEnvironment };
