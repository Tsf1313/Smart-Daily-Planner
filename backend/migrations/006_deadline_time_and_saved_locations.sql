-- due_at keeps the existing calendar date. due_time is optional Malaysia wall time.
SET @planner_sql = IF(EXISTS(SELECT 1 FROM information_schema.columns
  WHERE table_schema = DATABASE() AND table_name = 'entries' AND column_name = 'due_time'),
  'SELECT 1', 'ALTER TABLE entries ADD COLUMN due_time TIME NULL');
PREPARE planner_stmt FROM @planner_sql;
EXECUTE planner_stmt;
DEALLOCATE PREPARE planner_stmt;

CREATE TABLE IF NOT EXISTS saved_locations (
  id CHAR(36) PRIMARY KEY,
  owner_id CHAR(36) NOT NULL,
  name VARCHAR(150) NOT NULL,
  latitude DECIMAL(9,6) NOT NULL,
  longitude DECIMAL(9,6) NOT NULL,
  UNIQUE KEY saved_point (owner_id, latitude, longitude),
  FOREIGN KEY (owner_id) REFERENCES users(id) ON DELETE CASCADE
);
