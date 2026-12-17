@echo off
setlocal
cd /d "%~dp0"
where flutter >nul 2>&1 || (echo Install Flutter and add its bin directory to PATH. & goto failed)
call flutter pub get --enforce-lockfile || goto failed
call flutter run --no-pub %* || goto failed
exit /b 0
:failed
echo Check flutter doctor and connect an authorized device.
pause
exit /b 1
