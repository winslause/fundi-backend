@echo off
echo ========================================
echo    Fundi IP Address Updater
echo ========================================
echo.

echo Detecting your local IP address...
echo.

REM Get IP address using ipconfig
for /f "tokens=2 delims=:" %%a in ('ipconfig ^| findstr /c:"IPv4 Address"') do (
    set IP=%%a
    goto :found
)

:found
REM Remove leading space
set IP=%IP: =%

if "%IP%"=="" (
    echo ERROR: Could not detect IP address.
    echo Please make sure you are connected to a network.
    pause
    exit /b 1
)

echo Found IP Address: %IP%
echo.

echo Updating lib/config.dart...
echo.

REM Create a temporary PowerShell script to update the file
echo $content = Get-Content "lib/config.dart" -Raw > update_temp.ps1
echo $content = $content -replace "static const String baseUrl = 'http://[^/]+/fundi/backend/api';", "static const String baseUrl = 'http://%IP%/fundi/backend/api';" >> update_temp.ps1
echo Set-Content "lib/config.dart" $content >> update_temp.ps1

REM Run PowerShell script
powershell -ExecutionPolicy Bypass -File update_temp.ps1

REM Clean up
del update_temp.ps1

echo.
echo ========================================
echo    Configuration Updated Successfully!
echo ========================================
echo.
echo New base URL: http://%IP%/fundi/backend/api
echo.
echo Next steps:
echo   1. Make sure XAMPP Apache is running
echo   2. Restart your Flutter app
echo   3. The app will now use the new IP address
echo.
pause
