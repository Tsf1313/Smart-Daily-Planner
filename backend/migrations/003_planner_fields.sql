SET @planner_sql = IF(EXISTS(SELECT 1 FROM information_schema.columns
  WHERE table_schema = DATABASE() AND table_name = 'entries' AND column_name = 'category'),
  'SELECT 1', 'ALTER TABLE entries ADD COLUMN category VARCHAR(32) NOT NULL DEFAULT ''Study''');
PREPARE planner_stmt FROM @planner_sql;
EXECUTE planner_stmt;
DEALLOCATE PREPARE planner_stmt;
SET @planner_sql = IF(EXISTS(SELECT 1 FROM information_schema.columns
  WHERE table_schema = DATABASE() AND table_name = 'entries' AND column_name = 'priority'),
  'SELECT 1', 'ALTER TABLE entries ADD COLUMN priority VARCHAR(12) NOT NULL DEFAULT ''medium''');
PREPARE planner_stmt FROM @planner_sql;
EXECUTE planner_stmt;
DEALLOCATE PREPARE planner_stmt;
