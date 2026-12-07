-- ============================================================================
-- Gondar Smart Traffic - Role Audit & Remediation Script
-- Purpose: Identify and fix unauthorized self-registered officer accounts
-- Target: Aiven Cloud MySQL (defaultdb)
-- ============================================================================

-- Step 1: Show current user distribution
SELECT role, COUNT(*) AS user_count FROM users GROUP BY role ORDER BY role;

-- Step 2: List ALL users
SELECT id, username, role, plate_number, full_name, badge_number, station, created_at
FROM users ORDER BY role, created_at DESC;

-- Step 3: Identify LEGITIMATE admin/officer accounts (preserve these)
SELECT id, username, role, plate_number, badge_number, station, created_at,
    CASE 
        WHEN username = 'birihanekulu' THEN 'Super-user Admin'
        WHEN role = 'Officer' AND badge_number IS NOT NULL THEN 'Legitimate officer'
        WHEN role = 'Admin' THEN 'Admin account'
        ELSE 'Unknown'
    END AS account_type
FROM users WHERE role IN ('Admin', 'Officer') ORDER BY role, created_at;

-- Step 4: Identify SUSPICIOUS self-registered officers
SELECT id, username, role, plate_number, badge_number, station, created_at,
    'SUSPICIOUS: Self-registered with plate_number' AS issue
FROM users
WHERE role = 'Officer' AND plate_number IS NOT NULL AND badge_number IS NULL
  AND station IS NULL
ORDER BY created_at DESC;

-- Step 5: REMEDIATION (uncomment to execute)
/*
UPDATE users SET role = 'Driver'
WHERE role = 'Officer' AND plate_number IS NOT NULL
  AND badge_number IS NULL AND station IS NULL
  AND username != 'birihanekulu';
*/

-- Step 6: Post-remediation check
SELECT role, COUNT(*) AS user_count FROM users GROUP BY role ORDER BY role;
