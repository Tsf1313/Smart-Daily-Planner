-- One outstanding offer per administrator. Invitation IDs change on replacement.
CREATE TABLE IF NOT EXISTS admin_handovers (
  admin_id CHAR(36) PRIMARY KEY,
  recipient_id CHAR(36) NOT NULL,
  invitation_id CHAR(36) NOT NULL UNIQUE,
  expires_at DATETIME(3) NOT NULL,
  CONSTRAINT fk_handover_admin FOREIGN KEY (admin_id) REFERENCES users(id),
  CONSTRAINT fk_handover_recipient FOREIGN KEY (recipient_id) REFERENCES users(id)
) ENGINE=InnoDB;
