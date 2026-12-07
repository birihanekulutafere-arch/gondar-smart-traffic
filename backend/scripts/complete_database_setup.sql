-- ============================================================================
-- Gondar Smart Traffic - Complete Database Setup & Fix Script
-- Purpose: Create all tables from scratch with correct schema
-- Target: Aiven Cloud MySQL (defaultdb)
-- This is IDEMPOTENT - safe to run multiple times
-- ============================================================================

USE defaultdb;

-- Step 1: Create users table with correct ENUM
-- ============================================================================
CREATE TABLE IF NOT EXISTS users (
    id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    hashed_password VARCHAR(255) NOT NULL,
    role ENUM('Officer', 'Driver', 'Admin') NOT NULL,
    plate_number VARCHAR(20) NULL,
    full_name VARCHAR(100) NULL,
    badge_number VARCHAR(50) NULL,
    station VARCHAR(100) NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    INDEX idx_username (username),
    INDEX idx_badge_number (badge_number)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SELECT 'users table created/verified' AS status;

-- Step 2: Create fines table
-- ============================================================================
CREATE TABLE IF NOT EXISTS fines (
    id INT AUTO_INCREMENT PRIMARY KEY,
    plate_number VARCHAR(20) NOT NULL,
    violation_type ENUM('Speeding', 'Red_Light', 'No_Seatbelt', 'Wrong_Way', 'Illegal_Parking', 'Phone_Use') NOT NULL,
    amount_etb DECIMAL(10, 2) NOT NULL,
    gps_lat DECIMAL(9, 6) NOT NULL,
    gps_lon DECIMAL(9, 6) NOT NULL,
    issued_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    payment_status ENUM('Unpaid', 'Paid') NOT NULL DEFAULT 'Unpaid',
    paid_at DATETIME NULL,
    issued_by_user_id INT NULL,
    
    INDEX idx_plate_number (plate_number),
    INDEX idx_issued_at (issued_at),
    INDEX idx_payment_status (payment_status),
    
    CONSTRAINT fk_fine_issued_by 
        FOREIGN KEY (issued_by_user_id) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SELECT 'fines table created/verified' AS status;

-- Step 3: Create roads table
-- ============================================================================
CREATE TABLE IF NOT EXISTS roads (
    id INT AUTO_INCREMENT PRIMARY KEY,
    route_name VARCHAR(100) NOT NULL UNIQUE,
    road_status ENUM('Open', 'Congested', 'Closed', 'Accident', 'Construction') NOT NULL DEFAULT 'Open',
    gps_lat DECIMAL(9, 6) NOT NULL,
    gps_lon DECIMAL(9, 6) NOT NULL,
    description VARCHAR(500) NULL,
    last_updated DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    INDEX idx_road_status (road_status),
    INDEX idx_last_updated (last_updated)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SELECT 'roads table created/verified' AS status;

-- Step 4: Create notifications table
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
    
    INDEX idx_recipient_user (recipient_user_id),
    INDEX idx_read_status (read_status),
    INDEX idx_timestamp (timestamp),
    
    CONSTRAINT fk_notification_recipient 
        FOREIGN KEY (recipient_user_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_notification_fine 
        FOREIGN KEY (linked_fine_id) REFERENCES fines(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SELECT 'notifications table created/verified' AS status;

-- Step 5: Create device_tokens table
-- ============================================================================
CREATE TABLE IF NOT EXISTS device_tokens (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    token VARCHAR(255) NOT NULL UNIQUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    INDEX idx_user_id (user_id),
    INDEX idx_token (token),
    
    CONSTRAINT fk_device_token_user 
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SELECT 'device_tokens table created/verified' AS status;

-- Step 6: Seed default roads (Gondar routes)
-- ============================================================================
INSERT IGNORE INTO roads (route_name, road_status, gps_lat, gps_lon, description)
VALUES
    ('Piassa-Arada', 'Open', 12.608000, 37.468000, 'Central Gondar route'),
    ('Maraki-UoG', 'Open', 12.595000, 37.460000, 'University of Gondar route'),
    ('Azezo-Airport', 'Open', 12.530000, 37.465000, 'Airport access road'),
    ('Fasil Ghebbi area', 'Open', 12.610000, 37.465000, 'Historical castle area');

SELECT 'default roads seeded' AS status;

-- Step 7: Create/Update birihanekulu admin account
-- ============================================================================
-- Note: Password hash for 'muler0969' using bcrypt
-- Generate with: from passlib.context import CryptContext; CryptContext(schemes=["bcrypt"]).hash("muler0969")

-- Check if birihanekulu exists
SET @birihanekulu_exists = (SELECT COUNT(*) FROM users WHERE username = 'birihanekulu');

SELECT CONCAT('birihanekulu exists: ', @birihanekulu_exists) AS status;

-- If you need to reset password, run seed_user.py after this script
-- or manually update with correct bcrypt hash

-- Step 8: Verification
-- ============================================================================
SELECT '=== VERIFICATION: All tables ===' AS check;

SELECT 
    TABLE_NAME,
    TABLE_ROWS AS estimated_rows,
    CREATE_TIME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'defaultdb'
  AND TABLE_NAME IN ('users', 'fines', 'roads', 'notifications', 'device_tokens')
ORDER BY TABLE_NAME;

SELECT '=== VERIFICATION: User distribution ===' AS check;

SELECT 
    role,
    COUNT(*) AS count,
    GROUP_CONCAT(username SEPARATOR ', ') AS usernames
FROM users
GROUP BY role
ORDER BY role;

SELECT '✓ Complete database setup finished! Ready for Render deployment.' AS status;
