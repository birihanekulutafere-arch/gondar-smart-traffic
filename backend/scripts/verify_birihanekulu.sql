-- ============================================================================
-- Verify and Fix birihanekulu Admin User
-- Target: Aiven Cloud MySQL (defaultdb)
-- Purpose: Ensure birihanekulu exists with correct bcrypt password hash
-- ============================================================================

USE defaultdb;

-- Check if birihanekulu exists
SELECT '=== Check birihanekulu user ===' AS step;

SELECT 
    id,
    username,
    role,
    plate_number,
    LENGTH(hashed_password) AS password_hash_length,
    LEFT(hashed_password, 7) AS hash_prefix,
    created_at
FROM users
WHERE username = 'birihanekulu';

-- Note: bcrypt hashes start with $2b$ and are 60 characters long
-- Password for 'muler0969' should be a valid bcrypt hash

-- If user doesn't exist, you'll see zero rows
-- If user exists but password might be wrong, check hash_prefix = '$2b$12$'

-- To create/update birihanekulu user, run backend/seed_user.py
-- which generates the correct bcrypt hash for password 'muler0969'

SELECT '=== User count by role ===' AS step;
SELECT role, COUNT(*) AS count
FROM users
GROUP BY role
ORDER BY role;

-- If birihanekulu doesn't exist, run this locally:
-- cd backend
-- python seed_user.py

SELECT 'Verification complete! Check results above.' AS status;
