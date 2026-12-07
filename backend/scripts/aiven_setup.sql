-- ============================================================================
-- Gondar Smart Traffic - Aiven MySQL (defaultdb) Setup Script
-- Purpose: Create all required tables for competition demo
-- Target: Aiven Cloud MySQL (mysql-26977e7-gondar-smart-traffic.b.aivencloud.com:28504)
-- Database: defaultdb
-- ============================================================================

USE defaultdb;

-- Step 1: Create notifications table
-- ============================================================================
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

SELECT 'notifications table created/verified' AS status;

-- Step 2: Create device_tokens table
-- ============================================================================
CREATE TABLE IF NOT EXISTS device_tokens (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    token VARCHAR(255) NOT NULL UNIQUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    -- Foreign key constraints
    CONSTRAINT fk_device_token_user 
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    
    -- Indexes for query performance
    INDEX idx_user_id (user_id),
    INDEX idx_token (token)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SELECT 'device_tokens table created/verified' AS status;

-- Step 3: Extend users table with officer metadata
-- ============================================================================
-- Check if columns exist before adding
SET @dbname = DATABASE();
SET @tablename = 'users';
SET @columnname = 'full_name';
SET @preparedStatement = (SELECT IF(
  (
    SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
    WHERE
      (table_name = @tablename)
      AND (table_schema = @dbname)
      AND (column_name = @columnname)
  ) > 0,
  'SELECT ''full_name column already exists'' AS info;',
  'ALTER TABLE users ADD COLUMN full_name VARCHAR(100) NULL AFTER plate_number;'
));
PREPARE alterIfNotExists FROM @preparedStatement;
EXECUTE alterIfNotExists;
DEALLOCATE PREPARE alterIfNotExists;

SET @columnname = 'badge_number';
SET @preparedStatement = (SELECT IF(
  (
    SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
    WHERE
      (table_name = @tablename)
      AND (table_schema = @dbname)
      AND (column_name = @columnname)
  ) > 0,
  'SELECT ''badge_number column already exists'' AS info;',
  'ALTER TABLE users ADD COLUMN badge_number VARCHAR(50) NULL AFTER full_name, ADD INDEX idx_badge_number (badge_number);'
));
PREPARE alterIfNotExists FROM @preparedStatement;
EXECUTE alterIfNotExists;
DEALLOCATE PREPARE alterIfNotExists;

SET @columnname = 'station';
SET @preparedStatement = (SELECT IF(
  (
    SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
    WHERE
      (table_name = @tablename)
      AND (table_schema = @dbname)
      AND (column_name = @columnname)
  ) > 0,
  'SELECT ''station column already exists'' AS info;',
  'ALTER TABLE users ADD COLUMN station VARCHAR(100) NULL AFTER badge_number;'
));
PREPARE alterIfNotExists FROM @preparedStatement;
EXECUTE alterIfNotExists;
DEALLOCATE PREPARE alterIfNotExists;

SELECT 'users table extended with officer metadata' AS status;

-- Step 4: Verify all tables exist
-- ============================================================================
SELECT 
    'Tables verification' AS check_type,
    TABLE_NAME,
    TABLE_ROWS,
    CREATE_TIME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'defaultdb'
  AND TABLE_NAME IN ('users', 'fines', 'roads', 'notifications', 'device_tokens')
ORDER BY TABLE_NAME;

-- Step 5: Show current user distribution
-- ============================================================================
SELECT 
    '=== CURRENT USER DISTRIBUTION ===' AS info,
    role,
    COUNT(*) AS user_count
FROM users
GROUP BY role
ORDER BY role;

SELECT '✓ Setup complete! Ready for competition demo.' AS status;
