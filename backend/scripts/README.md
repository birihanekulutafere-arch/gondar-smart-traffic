# Database Scripts for Gondar Smart Traffic

## Overview
This directory contains SQL scripts for diagnosing, setting up, and maintaining the Aiven Cloud MySQL database.

## Scripts

### 1. diagnose_login_500.sql
**Purpose:** Diagnose HTTP 500 errors during login

**What it checks:**
- If users table exists
- Users table structure and column types
- Role ENUM definition
- If birihanekulu admin user exists
- If fines, roads, notifications, device_tokens tables exist
- Current user distribution by role

**How to run:**
`ash
# Option A: Using Aiven Web Console
1. Go to https://console.aiven.io
2. Select: mysql-26977e7-gondar-smart-traffic
3. Click 'Query Editor'
4. Copy-paste contents of diagnose_login_500.sql
5. Click 'Execute'
6. Review all diagnostic results

# Option B: Using MySQL client
mysql -h mysql-26977e7-gondar-smart-traffic.b.aivencloud.com -P 28504 -u avnadmin -p --ssl-mode=REQUIRED defaultdb < diagnose_login_500.sql
`

### 2. complete_database_setup.sql
**Purpose:** Create all required tables from scratch with correct schema

**What it does:**
- Creates users table with correct ENUM('Officer', 'Driver', 'Admin')
- Creates fines table with violation types and payment tracking
- Creates roads table for traffic status
- Creates notifications table for driver alerts
- Creates device_tokens table for FCM push notifications
- Seeds default Gondar roads
- Verifies all tables exist

**IMPORTANT:** This is IDEMPOTENT - safe to run multiple times

**How to run:**
`ash
# Option A: Using Aiven Web Console (RECOMMENDED)
1. Go to https://console.aiven.io
2. Select: mysql-26977e7-gondar-smart-traffic
3. Click 'Query Editor'
4. Copy-paste contents of complete_database_setup.sql
5. Click 'Execute'
6. Verify "Complete database setup finished!" message

# Option B: Using MySQL client
mysql -h mysql-26977e7-gondar-smart-traffic.b.aivencloud.com -P 28504 -u avnadmin -p --ssl-mode=REQUIRED defaultdb < complete_database_setup.sql
`

### 3. aiven_setup.sql (Original competition-ready script)
**Purpose:** Extend existing database with notification features

**What it does:**
- Creates notifications table
- Creates device_tokens table
- Extends users table with officer metadata (full_name, badge_number, station)

**Prerequisites:** Assumes users, fines, roads tables already exist

### 4. verify_database.sql
**Purpose:** Verify database integrity and structure

**What it checks:**
- All required tables exist
- User role distribution
- Table structures for notifications and device_tokens
- Sample user data

## Common Issues & Solutions

### Issue 1: HTTP 500 on Login - "birihanekulu" user
**Symptoms:** Android app shows "An error occurred (HTTP 500)" when logging in

**Diagnosis:**
1. Run diagnose_login_500.sql
2. Check DIAGNOSTIC 4: Does birihanekulu user exist?
3. Check DIAGNOSTIC 3: Is role ENUM correct?

**Solution A: Tables don't exist**
`ash
# Run complete database setup
mysql -h ... < complete_database_setup.sql

# Then create birihanekulu user
cd backend
python seed_user.py
`

**Solution B: Role ENUM mismatch**
If role ENUM shows 'officer', 'driver', 'admin' (lowercase), fix it:
`sql
USE defaultdb;
ALTER TABLE users MODIFY COLUMN role ENUM('Officer', 'Driver', 'Admin') NOT NULL;
`

**Solution C: birihanekulu doesn't exist**
`ash
cd backend
python seed_user.py
`

### Issue 2: Tables Missing After Render Deployment
**Symptoms:** Render logs show "Table 'defaultdb.users' doesn't exist"

**Root Cause:** SQLAlchemy's Base.metadata.create_all() may fail silently

**Solution:**
1. Run complete_database_setup.sql manually in Aiven Web Console
2. Restart Render service
3. Check Render logs for "Database tables created (or already exist)"

### Issue 3: Officer Metadata Columns Missing
**Symptoms:** Registration fails for officers, or column errors in logs

**Solution:**
Run iven_setup.sql to add full_name, badge_number, station columns

## Recommended Workflow

### First-Time Setup (Fresh Aiven Database)
`ash
# Step 1: Create all tables
mysql -h ... < complete_database_setup.sql

# Step 2: Create birihanekulu admin user
cd backend
python seed_user.py

# Step 3: Verify
mysql -h ... < verify_database.sql
`

### After Competition-Ready Upgrade
`ash
# If you already have users, fines, roads tables:
mysql -h ... < aiven_setup.sql

# Then verify
mysql -h ... < verify_database.sql
`

### Troubleshooting HTTP 500 Errors
`ash
# Step 1: Diagnose
mysql -h ... < diagnose_login_500.sql

# Step 2: Review Render logs
# Go to https://dashboard.render.com
# Select gondar-smart-traffic service
# Click 'Logs' tab
# Look for SQLAlchemy errors or traceback

# Step 3: Fix based on diagnosis
# If tables missing: run complete_database_setup.sql
# If user missing: run seed_user.py
# If ENUM wrong: run ALTER TABLE fix
`

## Environment Variables Required

For deploy_to_aiven.py Python script or local testing:
`ash
DB_HOST=mysql-26977e7-gondar-smart-traffic.b.aivencloud.com
DB_PORT=28504
DB_NAME=defaultdb
DB_USER=avnadmin
DB_PASSWORD=<your-aiven-password>
DB_SSL_MODE=REQUIRED
`

## Aiven Web Console Access
- URL: https://console.aiven.io
- Service: mysql-26977e7-gondar-smart-traffic
- Database: defaultdb
- Port: 28504

## Security Notes
- Never commit DB_PASSWORD to git
- Use environment variables for credentials
- .env files are gitignored by default
- Render environment variables are encrypted

## Support
If issues persist after running these scripts:
1. Check Render deployment logs
2. Verify environment variables are set correctly in Render dashboard
3. Test database connection from local machine using provided credentials
4. Review backend/database.py logs for initialization errors
