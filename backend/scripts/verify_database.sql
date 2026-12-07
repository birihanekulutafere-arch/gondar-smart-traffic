-- ============================================================================
-- Gondar Smart Traffic - Database Verification Script
-- Purpose: Verify all tables and data integrity
-- Target: Aiven Cloud MySQL (defaultdb)
-- ============================================================================

USE defaultdb;

-- Check 1: Verify all required tables exist
-- ============================================================================
SELECT '=== TABLE EXISTENCE CHECK ===' AS check_step;

SELECT 
    TABLE_NAME,
    TABLE_ROWS AS estimated_rows,
    ROUND((DATA_LENGTH + INDEX_LENGTH) / 1024 / 1024, 2) AS size_mb,
    CREATE_TIME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'defaultdb'
  AND TABLE_NAME IN ('users', 'fines', 'roads', 'notifications', 'device_tokens')
ORDER BY TABLE_NAME;

-- Check 2: Verify user roles distribution
-- ============================================================================
SELECT '=== USER ROLES DISTRIBUTION ===' AS check_step;

SELECT 
    role,
    COUNT(*) AS count,
    GROUP_CONCAT(username SEPARATOR ', ') AS usernames
FROM users
GROUP BY role
ORDER BY role;

-- Check 3: Verify notifications table structure
-- ============================================================================
SELECT '=== NOTIFICATIONS TABLE STRUCTURE ===' AS check_step;

DESCRIBE notifications;

-- Check 4: Verify device_tokens table structure
-- ============================================================================
SELECT '=== DEVICE_TOKENS TABLE STRUCTURE ===' AS check_step;

DESCRIBE device_tokens;

-- Check 5: Verify users table has officer metadata columns
-- ============================================================================
SELECT '=== USERS TABLE HAS OFFICER METADATA ===' AS check_step;

SELECT 
    COLUMN_NAME,
    COLUMN_TYPE,
    IS_NULLABLE,
    COLUMN_KEY
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'defaultdb'
  AND TABLE_NAME = 'users'
  AND COLUMN_NAME IN ('full_name', 'badge_number', 'station')
ORDER BY ORDINAL_POSITION;

-- Check 6: Sample data check
-- ============================================================================
SELECT '=== SAMPLE USERS (first 5) ===' AS check_step;

SELECT 
    id,
    username,
    role,
    plate_number,
    badge_number,
    station,
    created_at
FROM users
ORDER BY created_at DESC
LIMIT 5;

SELECT '✓ Verification complete!' AS status;
