@echo off
setlocal
chcp 65001 >nul

set "ADB=%~dp0..\..\tools\platform-tools\adb.exe"
if not exist "%ADB%" set "ADB=adb"

"%ADB%" devices | findstr /r /c:"[ ]device$" >nul
if errorlevel 1 (
    echo Quest не найден. Подключите шлем по USB, разблокируйте его и разрешите отладку.
    pause
    exit /b 1
)

set "DEST=%USERPROFILE%\Videos\Quest Recordings\VideoShots"
set "TMPDEST=%TEMP%\QuestVideoPull"
if exist "%TMPDEST%" rmdir /s /q "%TMPDEST%"
mkdir "%TMPDEST%"
if not exist "%DEST%" mkdir "%DEST%"

echo Копирую записи из шлема...
echo Папка назначения: %DEST%
echo.
"%ADB%" pull /sdcard/Oculus/VideoShots "%TMPDEST%"
if errorlevel 1 (
    echo.
    echo Не удалось скопировать записи.
    rmdir /s /q "%TMPDEST%"
    pause
    exit /b 1
)
xcopy "%TMPDEST%\VideoShots\*.mp4" "%DEST%\" /Y /Q >nul
if errorlevel 1 (
    echo.
    echo Записи скачаны, но не удалось перенести их в папку «Видео».
) else (
    echo.
    echo Готово.
)
rmdir /s /q "%TMPDEST%"
pause
