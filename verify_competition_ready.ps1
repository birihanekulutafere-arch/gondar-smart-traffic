# ============================================================================
# Gondar Smart Traffic - Competition Demo Verification Script
# Purpose: Verify critical security and configuration before deployment
# ============================================================================

Write-Host "`n=== GONDAR SMART TRAFFIC - VERIFICATION SCRIPT ===" -ForegroundColor Cyan
Write-Host "Verifying backend configuration and mobile app settings...`n"

$allPassed = $true

# 1. Verify app_config.dart uses cloud URL only
Write-Host "[1/5] Checking mobile app configuration..." -ForegroundColor Yellow
$appConfig = Get-Content "C:\Users\HP\Desktop\Gondar_Smart_Traffic\mobile_app\lib\config\app_config.dart" -Raw

if ($appConfig -match "gondar-smart-traffic.onrender.com") {
    Write-Host "  ✓ Cloud URL found: https://gondar-smart-traffic.onrender.com" -ForegroundColor Green
} else {
    Write-Host "  ✗ FAIL: Cloud URL not found in app_config.dart" -ForegroundColor Red
    $allPassed = $false
}

if ($appConfig -match "10\.139\.36\.143|localhost:8001|:8001") {
    Write-Host "  ✗ FAIL: Local IP or port 8001 found in app_config.dart" -ForegroundColor Red
    $allPassed = $false
} else {
    Write-Host "  ✓ No local IPs (10.139.36.143 or :8001) detected" -ForegroundColor Green
}

# 2. Verify backend auth.py enforces Driver role
Write-Host "`n[2/5] Checking backend role enforcement..." -ForegroundColor Yellow
$authRouter = Get-Content "C:\Users\HP\Desktop\Gondar_Smart_Traffic\backend\routers\auth.py" -Raw

if ($authRouter -match 'enforced_role\s*=\s*"Driver"' -or $authRouter -match "role='Driver'") {
    Write-Host "  ✓ Driver-only registration enforcement detected" -ForegroundColor Green
} else {
    Write-Host "  ✗ FAIL: Driver-only enforcement not found in auth.py" -ForegroundColor Red
    $allPassed = $false
}

# 3. Verify admin router exists
Write-Host "`n[3/5] Checking admin officer provisioning..." -ForegroundColor Yellow
if (Test-Path "C:\Users\HP\Desktop\Gondar_Smart_Traffic\backend\routers\admin.py") {
    Write-Host "  ✓ Admin router exists (admin.py)" -ForegroundColor Green
    
    $adminRouter = Get-Content "C:\Users\HP\Desktop\Gondar_Smart_Traffic\backend\routers\admin.py" -Raw
    if ($adminRouter -match "require_admin\(\)") {
        Write-Host "  ✓ Admin-only protection detected" -ForegroundColor Green
    } else {
        Write-Host "  ⚠ Warning: Admin protection not clearly detected" -ForegroundColor Yellow
    }
} else {
    Write-Host "  ✗ FAIL: admin.py router not found" -ForegroundColor Red
    $allPassed = $false
}

# 4. Verify notification service exists
Write-Host "`n[4/5] Checking notification infrastructure..." -ForegroundColor Yellow
if (Test-Path "C:\Users\HP\Desktop\Gondar_Smart_Traffic\backend\services\notification_service.py") {
    Write-Host "  ✓ Notification service exists" -ForegroundColor Green
} else {
    Write-Host "  ✗ FAIL: notification_service.py not found" -ForegroundColor Red
    $allPassed = $false
}

if (Test-Path "C:\Users\HP\Desktop\Gondar_Smart_Traffic\backend\routers\notifications.py") {
    Write-Host "  ✓ Notifications API router exists" -ForegroundColor Green
} else {
    Write-Host "  ✗ FAIL: notifications.py router not found" -ForegroundColor Red
    $allPassed = $false
}

# 5. Verify SQL audit script exists
Write-Host "`n[5/5] Checking SQL audit script..." -ForegroundColor Yellow
if (Test-Path "C:\Users\HP\Desktop\Gondar_Smart_Traffic\backend\scripts\audit_roles.sql") {
    Write-Host "  ✓ Role audit script exists (audit_roles.sql)" -ForegroundColor Green
} else {
    Write-Host "  ✗ FAIL: audit_roles.sql not found" -ForegroundColor Red
    $allPassed = $false
}

# Final status
Write-Host "`n=== VERIFICATION SUMMARY ===" -ForegroundColor Cyan
if ($allPassed) {
    Write-Host "✓ ALL CHECKS PASSED - Ready for competition demo!" -ForegroundColor Green
    Write-Host "`nNext steps:" -ForegroundColor Yellow
    Write-Host "  1. Run database migrations on Aiven MySQL"
    Write-Host "  2. Deploy backend to Render.com"
    Write-Host "  3. Build Flutter APK with: flutter build apk --release"
    Write-Host "  4. Test with 'birihanekulu' admin account"
} else {
    Write-Host "✗ SOME CHECKS FAILED - Review errors above" -ForegroundColor Red
    exit 1
}
