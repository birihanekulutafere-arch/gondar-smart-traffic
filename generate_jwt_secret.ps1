# Generate a secure JWT secret key for Render environment variables

Write-Host "================================================================================" -ForegroundColor Cyan
Write-Host "  GENERATE JWT_SECRET_KEY FOR RENDER.COM" -ForegroundColor Cyan
Write-Host "================================================================================" -ForegroundColor Cyan
Write-Host ""

# Generate a secure 64-character random string using Python
Write-Host "Generating secure 64-character random string..." -ForegroundColor Yellow
Write-Host ""

try {
    $jwtSecret = python -c "import secrets; print(secrets.token_urlsafe(48))"
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "SUCCESS! Copy this JWT_SECRET_KEY to Render Environment:" -ForegroundColor Green
        Write-Host ""
        Write-Host "JWT_SECRET_KEY=$jwtSecret" -ForegroundColor White -BackgroundColor DarkGreen
        Write-Host ""
        Write-Host "================================================================================" -ForegroundColor Cyan
        Write-Host "NEXT STEPS:" -ForegroundColor Cyan
        Write-Host "1. Go to https://dashboard.render.com" -ForegroundColor White
        Write-Host "2. Select: gondar-smart-traffic service" -ForegroundColor White
        Write-Host "3. Click: Environment tab" -ForegroundColor White
        Write-Host "4. Add Environment Variable:" -ForegroundColor White
        Write-Host "   Key: JWT_SECRET_KEY" -ForegroundColor Yellow
        Write-Host "   Value: $jwtSecret" -ForegroundColor Yellow
        Write-Host "5. Click: Save Changes" -ForegroundColor White
        Write-Host "================================================================================" -ForegroundColor Cyan
    } else {
        throw "Python command failed"
    }
} catch {
    Write-Host "ERROR: Python not found or failed. Using PowerShell fallback..." -ForegroundColor Red
    Write-Host ""
    
    # Fallback: Generate using PowerShell
    $bytes = New-Object byte[] 48
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $rng.GetBytes($bytes)
    $jwtSecret = [Convert]::ToBase64String($bytes)
    
    Write-Host "SUCCESS! Copy this JWT_SECRET_KEY to Render Environment:" -ForegroundColor Green
    Write-Host ""
    Write-Host "JWT_SECRET_KEY=$jwtSecret" -ForegroundColor White -BackgroundColor DarkGreen
    Write-Host ""
}

Write-Host ""
Write-Host "Press any key to exit..."
$null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
