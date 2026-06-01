@echo off
echo ========================================
echo Traccar Client Build Script
echo ========================================

REM Set Flutter path
set PATH=D:\Programs\flutter\bin;%PATH%

REM Set Java Home (adjust if Android Studio is in different location)
if exist "D:\Programs\Android\Android Studio\jbr" (
    set JAVA_HOME=D:\Programs\Android\Android Studio\jbr
) else if exist "C:\Program Files\Android\Android Studio\jbr" (
    set JAVA_HOME=C:\Program Files\Android\Android Studio\jbr
) else (
    echo WARNING: Java not found in default location
    echo Please set JAVA_HOME manually
)

echo.
echo Cleaning previous build...
if exist build rmdir /s /q build

echo.
echo Getting dependencies...
flutter pub get

echo.
echo Building APK...
flutter build apk --release

echo.
echo ========================================
if %ERRORLEVEL% EQU 0 (
    echo Build SUCCESS!
    echo APK location: build\app\outputs\flutter-apk\app-release.apk
) else (
    echo Build FAILED!
)
echo ========================================
pause
