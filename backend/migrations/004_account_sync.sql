CREATE TABLE IF NOT EXISTS user_preferences (
  user_id CHAR(36) PRIMARY KEY,
  notifications_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  default_reminder_minutes SMALLINT NULL,
  week_starts_monday BOOLEAN NOT NULL DEFAULT TRUE,
  updated_at TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS notification_history (
  user_id CHAR(36) NOT NULL,
  entry_id CHAR(36) NOT NULL,
  notification_type ENUM('Deadline','Overdue','Reminder') NOT NULL,
  scheduled_at DATETIME NOT NULL,
  is_read BOOLEAN NOT NULL DEFAULT TRUE,
  is_dismissed BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (user_id,entry_id,notification_type,scheduled_at),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (entry_id) REFERENCES entries(id) ON DELETE CASCADE
);

SET @planner_sql = IF(EXISTS(SELECT 1 FROM information_schema.columns
  WHERE table_schema = DATABASE() AND table_name = 'entries' AND column_name = 'completed_at'),
  'SELECT 1', 'ALTER TABLE entries ADD COLUMN completed_at TIMESTAMP(3) NULL');
PREPARE planner_stmt FROM @planner_sql;
EXECUTE planner_stmt;
DEALLOCATE PREPARE planner_stmt;

SET @planner_sql = IF(EXISTS(SELECT 1 FROM information_schema.columns
  WHERE table_schema = DATABASE() AND table_name = 'routine_occurrences' AND column_name = 'completed_at'),
  'SELECT 1', 'ALTER TABLE routine_occurrences ADD COLUMN completed_at TIMESTAMP(3) NULL');
PREPARE planner_stmt FROM @planner_sql;
EXECUTE planner_stmt;
DEALLOCATE PREPARE planner_stmt;
