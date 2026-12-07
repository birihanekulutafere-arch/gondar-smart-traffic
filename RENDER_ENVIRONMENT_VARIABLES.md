# GONDAR SMART TRAFFIC - RENDER ENVIRONMENT VARIABLES

## Required Environment Variables for Render.com Deployment

Copy these exact key-value pairs into your Render Environment tab:

### Database Configuration (Aiven MySQL)
```
DB_HOST=mysql-26977e7-gondar-smart-traffic.b.aivencloud.com
DB_PORT=28504
DB_NAME=defaultdb
DB_USER=avnadmin
DB_PASSWORD=<YOUR_AIVEN_PASSWORD>
DB_SSL_MODE=REQUIRED
```

**IMPORTANT:** Replace `<YOUR_AIVEN_PASSWORD>` with your actual Aiven MySQL password from the Aiven console.

### JWT Authentication
```
JWT_SECRET_KEY=<GENERATE_64_CHAR_RANDOM_STRING>
JWT_ALGORITHM=HS256
```

**IMPORTANT:** Generate a secure 64-character random string for JWT_SECRET_KEY

#### How to Generate JWT_SECRET_KEY:

**Option A: Using Python (Recommended)**
```bash
python -c "import secrets; print(secrets.token_urlsafe(48))"
```

**Option B: Using PowerShell**
```powershell
-join ((48..122) | Get-Random -Count 64 | ForEach-Object {[char]$_})
```

**Option C: Using OpenSSL**
```bash
openssl rand -base64 48
```

Copy the output and paste it as the value for JWT_SECRET_KEY in Render.

### Firebase Cloud Messaging (Optional)
```
FIREBASE_SERVICE_ACCOUNT_JSON=<PASTE_FIREBASE_JSON_HERE>
```

**NOTE:** This is optional. The backend gracefully degrades if not provided.
To add FCM support, paste the entire Firebase service account JSON file content as a single-line string.

## How to Set Environment Variables in Render

1. Go to https://dashboard.render.com
2. Select your `gondar-smart-traffic` service
3. Click the **Environment** tab
4. Click **Add Environment Variable**
5. Add each key-value pair from above
6. Click **Save Changes**
7. Render will automatically redeploy with the new variables

## Verification Checklist

After setting environment variables:
- [ ] All 6 required variables are set (DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD, DB_SSL_MODE)
- [ ] JWT_SECRET_KEY is set with a secure 64-character random string
- [ ] JWT_ALGORITHM is set to HS256
- [ ] DB_PASSWORD matches your Aiven MySQL password
- [ ] No typos in variable names (they are case-sensitive)
- [ ] No extra spaces in values

## Common Issues

### Issue: "Database connection failed"
**Check:**
- DB_PASSWORD is correct (copy from Aiven console)
- DB_SSL_MODE is set to REQUIRED (not "required" or "Required")
- DB_HOST matches exactly: mysql-26977e7-gondar-smart-traffic.b.aivencloud.com
- DB_PORT is 28504 (not 3306)
- DB_NAME is defaultdb (not gondar_traffic_db)

### Issue: "JWT token creation failed"
**Check:**
- JWT_SECRET_KEY is set and is at least 32 characters long
- JWT_ALGORITHM is set to HS256 (all uppercase)

### Issue: "SSL connection error"
**Fix:**
- Ensure DB_SSL_MODE is REQUIRED (not PREFERRED or DISABLED)
- Aiven requires SSL connections for security

## Security Notes

1. **Never commit these values to git** - They are secrets!
2. **JWT_SECRET_KEY should be unique** - Don't use example values
3. **DB_PASSWORD should be strong** - Aiven generates secure passwords
4. **Firebase JSON contains private keys** - Keep it secret

## Example Values (DO NOT USE IN PRODUCTION)

```
# EXAMPLE ONLY - Generate your own!
JWT_SECRET_KEY=abc123...xyz789  # 64 random characters
DB_PASSWORD=your-secure-aiven-password-here
```
