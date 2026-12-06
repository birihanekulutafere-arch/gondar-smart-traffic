@echo off
cd /d C:\Users\HP\Desktop\Gondar_Smart_Traffic\mobile_app
echo Starting APK build...
flutter build apk --release --dart-define=API_BASE_URL=http://10.139.36.143:8001 > build_output.log 2>&1
echo Build completed. Exit code: %ERRORLEVEL%
exit /b %ERRORLEVEL%
