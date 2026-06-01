@echo off
echo ========================================
echo Create Android Keystore for Signing
echo ========================================
echo.

set KEYSTORE_PATH=%~dp0traccar-release-key.jks

set KEYTOOL_PATH=D:\Programs\Android\Android Studio\jbr\bin\keytool.exe

echo Creating keystore at: %KEYSTORE_PATH%
echo.
echo You will be asked to enter:
echo 1. Keystore password (remember it!)
echo 2. Key password (can be same as keystore password)
echo 3. Your name, organization, etc.
echo.

"%KEYTOOL_PATH%" -genkey -v -keystore "%KEYSTORE_PATH%" -keyalg RSA -keysize 2048 -validity 10000 -alias traccar

if %ERRORLEVEL% EQU 0 (
    echo.
    echo ========================================
    echo Keystore created successfully!
    echo ========================================
    echo.
    echo Now create android\key.properties file with:
    echo storePassword=YOUR_PASSWORD
    echo keyPassword=YOUR_PASSWORD
    echo keyAlias=traccar
    echo storeFile=%KEYSTORE_PATH%
    echo.
    echo Then run: flutter build apk --release
) else (
    echo.
    echo Failed to create keystore!
    echo Make sure Java keytool is in your PATH
)

pause
