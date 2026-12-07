# ============================================================================
# Gondar Smart Traffic - Flutter APK Build Script
# Purpose: Clean and build release APK for competition demo
# ============================================================================

Write-Host "`n=== GONDAR SMART TRAFFIC - APK BUILD SCRIPT ===" -ForegroundColor Cyan
Write-Host "Building release APK for Android...`n"

$mobileAppPath = "C:\Users\HP\Desktop\Gondar_Smart_Traffic\mobile_app"

# Step 1: Verify app_config.dart
Write-Host "[1/4] Verifying app configuration..." -ForegroundColor Yellow
$appConfig = Get-Content "$mobileAppPath\lib\config\app_config.dart" -Raw

if ($appConfig -match "gondar-smart-traffic.onrender.com") {
    Write-Host "  ✓ Cloud URL configured correctly" -ForegroundColor Green
} else {
    Write-Host "  ✗ ERROR: Cloud URL not found!" -ForegroundColor Red
    exit 1
}

# Step 2: Flutter clean
Write-Host "`n[2/4] Running flutter clean..." -ForegroundColor Yellow
Set-Location $mobileAppPath
flutter clean
if ($LASTEXITCODE -ne 0) {
    Write-Host "  ✗ Flutter clean failed" -ForegroundColor Red
    exit 1
}
Write-Host "  ✓ Clean completed" -ForegroundColor Green

# Step 3: Flutter pub get
Write-Host "`n[3/4] Running flutter pub get..." -ForegroundColor Yellow
flutter pub get
if ($LASTEXITCODE -ne 0) {
    Write-Host "  ✗ Flutter pub get failed" -ForegroundColor Red
    exit 1
}
Write-Host "  ✓ Dependencies fetched" -ForegroundColor Green

# Step 4: Build release APK
Write-Host "`n[4/4] Building release APK..." -ForegroundColor Yellow
Write-Host "  This may take 5-10 minutes..." -ForegroundColor Gray
flutter build apk --release

if ($LASTEXITCODE -eq 0) {
    Write-Host "`n  ✓ BUILD SUCCESSFUL!" -ForegroundColor Green
    
    $apkPath = "$mobileAppPath\build\app\outputs\flutter-apk\app-release.apk"
    if (Test-Path $apkPath) {
        $apk = Get-Item $apkPath
        $sizeMB = [math]::Round($apk.Length / 1MB, 2)
        
        Write-Host "`n=== APK DETAILS ===" -ForegroundColor Cyan
        Write-Host "  Location: $($apk.FullName)" -ForegroundColor White
        Write-Host "  Size: $sizeMB MB" -ForegroundColor White
        Write-Host "  Created: $($apk.LastWriteTime)" -ForegroundColor White
        Write-Host "`n✓ APK ready for installation on Android devices!" -ForegroundColor Green
    } else {
        Write-Host "  ⚠ Warning: APK file not found at expected location" -ForegroundColor Yellow
    }
} else {
    Write-Host "`n  ✗ BUILD FAILED" -ForegroundColor Red
    Write-Host "  Check the output above for errors" -ForegroundColor Yellow
    exit 1
}
