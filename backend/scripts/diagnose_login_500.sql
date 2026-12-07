-- ============================================================================
-- Gondar Smart Traffic - Database Diagnostic & Repair Script
-- Purpose: Diagnose HTTP 500 login errors and fix schema/data issues
-- Target: Aiven Cloud MySQL (defaultdb)
-- RUN THIS FIRST to identify the issue
-- ============================================================================

USE defaultdb;

-- Diagnostic 1: Check if users table exists
-- ============================================================================
SELECT '=== DIAGNOSTIC 1: Check users table exists ===' AS step;

SELECT 
    COUNT(*) AS users_table_exists
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'defaultdb' AND TABLE_NAME = 'users';

-- Diagnostic 2: Check users table structure (if exists)
-- ============================================================================
SELECT '=== DIAGNOSTIC 2: Users table structure ===' AS step;

SELECT 
    COLUMN_NAME,
    COLUMN_TYPE,
    IS_NULLABLE,
    COLUMN_DEFAULT,
    COLUMN_KEY,
    EXTRA
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'defaultdb'
  AND TABLE_NAME = 'users'
ORDER BY ORDINAL_POSITION;

-- Diagnostic 3: Check role ENUM values
-- ============================================================================
SELECT '=== DIAGNOSTIC 3: Role ENUM definition ===' AS step;

SELECT 
    COLUMN_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'defaultdb'
  AND TABLE_NAME = 'users'
  AND COLUMN_NAME = 'role';

-- Diagnostic 4: Check if birihanekulu exists
-- ============================================================================
SELECT '=== DIAGNOSTIC 4: Check birihanekulu user ===' AS step;

SELECT 
    id,
    username,
    role,
    plate_number,
    LENGTH(hashed_password) AS password_hash_length,
    created_at
FROM users
WHERE username = 'birihanekulu';

-- Diagnostic 5: Check all users (count and roles)
-- ============================================================================
SELECT '=== DIAGNOSTIC 5: User distribution ===' AS step;

SELECT 
    role,
    COUNT(*) AS count
FROM users
GROUP BY role
ORDER BY role;

-- Diagnostic 6: Check fines table exists
-- ============================================================================
SELECT '=== DIAGNOSTIC 6: Check fines table exists ===' AS step;

SELECT 
    COUNT(*) AS fines_table_exists
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'defaultdb' AND TABLE_NAME = 'fines';

-- Diagnostic 7: Check roads table exists
-- ============================================================================
SELECT '=== DIAGNOSTIC 7: Check roads table exists ===' AS step;

SELECT 
    COUNT(*) AS roads_table_exists
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'defaultdb' AND TABLE_NAME = 'roads';

-- Diagnostic 8: Check notifications table exists
-- ============================================================================
SELECT '=== DIAGNOSTIC 8: Check notifications table exists ===' AS step;

SELECT 
    COUNT(*) AS notifications_table_exists
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'defaultdb' AND TABLE_NAME = 'notifications';

-- Diagnostic 9: Check device_tokens table exists
-- ============================================================================
SELECT '=== DIAGNOSTIC 9: Check device_tokens table exists ===' AS step;

SELECT 
    COUNT(*) AS device_tokens_table_exists
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'defaultdb' AND TABLE_NAME = 'device_tokens';

SELECT '✓ Diagnostics complete! Review results above to identify issue.' AS status;
