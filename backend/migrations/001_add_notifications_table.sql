-- Migration: Add notifications table
-- Purpose: Store notification records for drivers when fines/incidents are reported
-- Date: 2024-12-07

CREATE TABLE IF NOT EXISTS notifications (
    id INT AUTO_INCREMENT PRIMARY KEY,
    recipient_user_id INT NOT NULL,
    linked_fine_id INT NULL,
    linked_plate VARCHAR(20) NULL,
    violation_summary VARCHAR(500) NOT NULL,
    gondar_location VARCHAR(200) NOT NULL,
    timestamp DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    read_status ENUM('Unread', 'Read') NOT NULL DEFAULT 'Unread',
    
    -- Foreign key constraints
    CONSTRAINT fk_notification_recipient 
        FOREIGN KEY (recipient_user_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_notification_fine 
        FOREIGN KEY (linked_fine_id) REFERENCES fines(id) ON DELETE SET NULL,
    
    -- Indexes for query performance
    INDEX idx_recipient_user (recipient_user_id),
    INDEX idx_read_status (read_status),
    INDEX idx_timestamp (timestamp)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Verification query
SELECT 'notifications table created' AS status;
