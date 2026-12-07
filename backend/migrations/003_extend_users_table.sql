-- Migration: Extend users table with officer metadata
-- Purpose: Add full_name, badge_number, station for officer accounts
-- Date: 2024-12-07

ALTER TABLE users 
    ADD COLUMN IF NOT EXISTS full_name VARCHAR(100) NULL AFTER plate_number,
    ADD COLUMN IF NOT EXISTS badge_number VARCHAR(50) NULL AFTER full_name,
    ADD COLUMN IF NOT EXISTS station VARCHAR(100) NULL AFTER badge_number;

-- Add index for badge_number lookups
ALTER TABLE users ADD INDEX IF NOT EXISTS idx_badge_number (badge_number);

-- Verification query
SELECT 'users table extended with officer metadata' AS status;
