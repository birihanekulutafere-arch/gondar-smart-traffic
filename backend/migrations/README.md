# Database Migrations for Competition-Ready Upgrade

## Migration Files

### 001_add_notifications_table.sql
Creates the `notifications` table to store notification records for drivers when fines/incidents are reported.

**Columns:**
- id: Primary key
- recipient_user_id: Foreign key to users.id (CASCADE delete)
- linked_fine_id: Foreign key to fines.id (SET NULL on delete)
- linked_plate: Plate number associated with notification
- violation_summary: Brief description of the violation
- gondar_location: Location description in Gondar
- timestamp: When notification was created
- read_status: ENUM('Unread', 'Read')

**Indexes:**
- idx_recipient_user (recipient_user_id)
- idx_read_status (read_status)
- idx_timestamp (timestamp)

### 002_add_device_tokens_table.sql
Creates the `device_tokens` table to store FCM device tokens for push notifications.

**Columns:**
- id: Primary key
- user_id: Foreign key to users.id (CASCADE delete)
- token: FCM device token (UNIQUE)
- created_at: Token registration timestamp
- updated_at: Last token update timestamp

**Indexes:**
- idx_user_id (user_id)
- idx_token (token)

### 003_extend_users_table.sql
Extends the `users` table with officer metadata fields.

**New Columns:**
- full_name: Officer full name (VARCHAR 100)
- badge_number: Officer badge/ID number (VARCHAR 50)
- station: Officer station/department (VARCHAR 100)

**Indexes:**
- idx_badge_number (badge_number)

## Running Migrations on Aiven Cloud MySQL

### Option 1: Using MySQL Client
```bash
mysql -h mysql-26977e7-gondar-smart-traffic.b.aivencloud.com \
      -P 28504 \
      -u avnadmin \
      -p \
      --ssl-mode=REQUIRED \
      defaultdb < backend/migrations/001_add_notifications_table.sql

mysql -h mysql-26977e7-gondar-smart-traffic.b.aivencloud.com \
      -P 28504 \
      -u avnadmin \
      -p \
      --ssl-mode=REQUIRED \
      defaultdb < backend/migrations/002_add_device_tokens_table.sql

mysql -h mysql-26977e7-gondar-smart-traffic.b.aivencloud.com \
      -P 28504 \
      -u avnadmin \
      -p \
      --ssl-mode=REQUIRED \
      defaultdb < backend/migrations/003_extend_users_table.sql
```

### Option 2: Using Aiven Web Console
1. Log in to Aiven Console
2. Navigate to your MySQL service
3. Open the SQL Query Editor
4. Copy and paste each migration file content
5. Execute each migration in order (001, 002, 003)

### Verification Queries
```sql
-- Check notifications table
SHOW CREATE TABLE notifications;
SELECT COUNT(*) FROM notifications;

-- Check device_tokens table
SHOW CREATE TABLE device_tokens;
SELECT COUNT(*) FROM device_tokens;

-- Check users table extensions
DESCRIBE users;
SHOW INDEX FROM users WHERE Key_name = 'idx_badge_number';
```

## Rollback Strategy

### Rollback notifications table
```sql
DROP TABLE IF EXISTS notifications;
```

### Rollback device_tokens table
```sql
DROP TABLE IF EXISTS device_tokens;
```

### Rollback users table extensions
```sql
ALTER TABLE users 
    DROP COLUMN IF EXISTS full_name,
    DROP COLUMN IF EXISTS badge_number,
    DROP COLUMN IF EXISTS station,
    DROP INDEX IF EXISTS idx_badge_number;
```
