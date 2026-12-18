@echo off
title SkinAI Fast Launcher
cd /d "%~dp0"

set "FLUTTER_BIN=%USERPROFILE%\src\flutter\bin"
set "ANDROID_HOME=%LOCALAPPDATA%\Android\Sdk"
set "JAVA_HOME=C:\Program Files\Android\Android Studio\jbr"
set "PATH=%FLUTTER_BIN%;C:\Program Files\Git\cmd;%ANDROID_HOME%\platform-tools;%ANDROID_HOME%\emulator;%ANDROID_HOME%\cmdline-tools\latest\bin;%PATH%"
set "APK_PATH=build\app\outputs\flutter-apk\app-debug.apk"

echo ========================================================
echo   SkinAI - Pelancar Pantas (Workshop II)
echo ========================================================
echo.

echo [1/3] Menyemak telefon atau emulator Android...
adb start-server >nul 2>&1
adb devices | findstr /R /C:"device$" >nul
if errorlevel 1 (
    echo Tiada telefon USB dikesan. Membuka Emulator Android ^(Pixel_4a^)...
    call flutter emulators --launch Pixel_4a
    echo Menunggu emulator selesai boot ^(sekitar 20-45 saat^)...
    adb wait-for-device
    :wait_boot
    for /f "delims=" %%i in ('adb shell getprop sys.boot_completed 2^>nul') do set BOOTED=%%i
    if not "%BOOTED%"=="1" (
        timeout /t 3 /nobreak >nul
        goto wait_boot
    )
    timeout /t 3 /nobreak >nul
)

if exist "%APK_PATH%" (
    echo.
    echo [2/3] Memasang APK SkinAI yang telah siap dibina ^(Pantas - tanpa tunggu Gradle^)...
    adb install -r "%APK_PATH%"
    echo.
    echo [3/3] Membuka aplikasi SkinAI di skrin...
    adb shell am start -n com.example.skinai_app/.MainActivity
    echo.
    echo SIAP! Aplikasi SkinAI kini terbuka di Emulator / Telefon anda.
    echo ^(Jika anda ubah kod Dart dan mahu bina semula, jalankan: flutter run^)
) else (
    echo.
    echo [2/3] Membina dan melancarkan aplikasi SkinAI...
    call flutter pub get
    call flutter run
)

echo.
pause
