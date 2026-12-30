-- Keep ordered checklist items and occurrence dates with their owning entry.
SET @planner_sql = IF(EXISTS(SELECT 1 FROM information_schema.columns
  WHERE table_schema = DATABASE() AND table_name = 'entries' AND column_name = 'subtasks'),
  'SELECT 1', 'ALTER TABLE entries ADD COLUMN subtasks JSON NULL, ADD COLUMN checklist_version INT UNSIGNED NOT NULL DEFAULT 0');
PREPARE planner_stmt FROM @planner_sql;
EXECUTE planner_stmt;
DEALLOCATE PREPARE planner_stmt;
