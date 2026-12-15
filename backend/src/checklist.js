const { randomUUID } = require("node:crypto");
const { validDateOnly } = require("./validation");

// Only titles and order are editable here. Progress belongs to the saved ID.
function editChecklist(input, existing = []) {
  if (!Array.isArray(input) || input.length > 50) return null;
  const saved = new Map(existing.map(item => [item.id, item]));
  const items = [];
  for (const row of input) {
    if (typeof row?.title !== "string") return null;
    const title = row.title.trim();
    if (!title || title.length > 150) return null;
    if (row.id === undefined) {
      items.push({ id: randomUUID(), title, isCompleted: false, completedDates: [] });
    } else {
      const previous = saved.get(row.id);
      if (!previous) return null;
      items.push({ ...previous, title });
      saved.delete(row.id);
    }
  }
  return items;
}

function setProgress(entry, item, done, date) {
  if (typeof done !== "boolean") return null;
  if (entry.kind === "deadline") return date == null ? { ...item, isCompleted: done } : null;
  if (!validDateOnly(date) || date < entry.startDate || (entry.repeatUntil && date > entry.repeatUntil)) return null;
  const weekday = new Date(date + "T00:00:00Z").getUTCDay() || 7;
  if (entry.repeat === "weekly" && !entry.weekdays.includes(weekday)) return null;
  if (entry.repeat === "none" && date !== entry.startDate) return null;
  const dates = new Set(item.completedDates);
  if (done) dates.add(date);
  else dates.delete(date);
  return { ...item, completedDates: [...dates].sort() };
}

module.exports = { editChecklist, setProgress };
