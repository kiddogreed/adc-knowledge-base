@echo off
:: ================================================================
:: stop-springboot-all.bat — Stop ADC Spring Boot version (all services)
::
:: Stops (in order):
::   1. Spring Boot app   (port 3001)
::   2. Ollama            (port 11434)
::   3. PostgreSQL Docker (postgres-pgvector, port 5433)
::
:: For Node ADC — use: stop-node-all.bat
:: ================================================================

setlocal EnableDelayedExpansion
set "SCRIPT_DIR=%~dp0"
set "PIDS_DIR=%SCRIPT_DIR%.pids"

echo.
echo ====================================================
echo   ADC Spring Boot Version — Stop All Services
echo ====================================================
echo.

:: ── 1. Spring Boot App (port 3001) ────────────────────────────────────────
echo [1/3] Stopping Spring Boot app (port 3001)...

set "SB_PID_FILE=%PIDS_DIR%\springboot.pid"
if exist "%SB_PID_FILE%" (
    set /p SB_PID=<"%SB_PID_FILE%"
    taskkill /PID !SB_PID! /T /F >nul 2>&1
    if !ERRORLEVEL! == 0 (
        echo   OK  Spring Boot process stopped  (PID: !SB_PID!)
    ) else (
        echo   WARN  PID !SB_PID! not found — may have already exited
    )
    del "%SB_PID_FILE%" >nul 2>&1
) else (
    echo   WARN  No PID file found ^(.pids\springboot.pid^)
    echo         Searching for process on port 3001...
    for /f "tokens=5" %%a in ('netstat -aon ^| findstr ":3001 " ^| findstr "LISTENING"') do (
        set "PORT_PID=%%a"
        if defined PORT_PID (
            taskkill /PID !PORT_PID! /T /F >nul 2>&1
            echo   OK  Killed process on port 3001 ^(PID: !PORT_PID!^)
            set "PORT_PID="
        )
    )
)

:: ── 2. Ollama (port 11434) ────────────────────────────────────────────────
echo.
echo [2/3] Stopping Ollama (port 11434)...
echo   NOTE  On Windows, Ollama runs as a tray app that auto-restarts the server.
echo         Killing the tray app first to prevent immediate restart...

:: Kill tray app first — prevents ollama.exe from being respawned
taskkill /IM "ollama app.exe" /T /F >nul 2>&1
if !ERRORLEVEL! == 0 (
    echo   OK  Ollama tray app stopped
) else (
    echo   INFO  Ollama tray app was not running ^(or already stopped^)
)

:: Now stop the Ollama server process
set "OLLAMA_PID_FILE=%PIDS_DIR%\ollama.pid"
if exist "%OLLAMA_PID_FILE%" (
    set /p OLLAMA_PID=<"%OLLAMA_PID_FILE%"
    taskkill /PID !OLLAMA_PID! /T /F >nul 2>&1
    if !ERRORLEVEL! == 0 (
        echo   OK  Ollama server stopped  ^(PID: !OLLAMA_PID!^)
    ) else (
        echo   WARN  Saved PID !OLLAMA_PID! not found — trying by name...
        taskkill /IM ollama.exe /T /F >nul 2>&1
        if !ERRORLEVEL! == 0 (
            echo   OK  Stopped ollama.exe by name
        ) else (
            echo   WARN  ollama.exe not found in running processes
        )
    )
    del "%OLLAMA_PID_FILE%" >nul 2>&1
) else (
    echo   WARN  No PID file found — trying by executable name...
    taskkill /IM ollama.exe /T /F >nul 2>&1
    if !ERRORLEVEL! == 0 (
        echo   OK  Stopped ollama.exe by name
    ) else (
        echo   WARN  ollama.exe not found in running processes
    )
)

:: ── 3. PostgreSQL Docker container ───────────────────────────────────────
echo.
echo [3/3] Stopping PostgreSQL Docker container (postgres-pgvector)...

:: Guard: do not stop shared database if Node app is still running on port 3000
netstat -ano 2>nul | findstr ":3000 " | findstr "LISTENING" >nul 2>&1
if !ERRORLEVEL! == 0 (
    echo   WARN  Node.js app appears to be running on port 3000 and uses this database.
    echo         Stopping postgres now would break it.
    echo         Stop the Node app first:  stop-node-all.bat
    echo         Skipping Docker stop.
) else (
    docker ps --format "{{.Names}}" 2>nul | findstr /x "postgres-pgvector" >nul 2>&1
    if !ERRORLEVEL! == 0 (
        docker stop postgres-pgvector >nul 2>&1
        echo   OK  Container 'postgres-pgvector' stopped
    ) else (
        echo   WARN  Container 'postgres-pgvector' was not running
    )
)

:: ── Summary ───────────────────────────────────────────────────────────────
echo.
echo ====================================================
echo   ADC Spring Boot services stopped.
echo.
echo   To restart:
echo     start-springboot-all.bat
echo ====================================================
echo.

endlocal
