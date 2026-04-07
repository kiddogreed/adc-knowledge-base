@echo off
:: ================================================================
:: stop-node-all.bat — Stop ADC Node version (all services)
::
:: Stops (in order):
::   1. TypeScript / Node.js app  (port 3000)
::   2. Ollama                    (port 11434)
::   3. PostgreSQL Docker         (postgres-pgvector, port 5433)
::
:: For Spring Boot ADC — use: stop-springboot-all.bat
:: ================================================================

setlocal EnableDelayedExpansion
set "SCRIPT_DIR=%~dp0"
set "PIDS_DIR=%SCRIPT_DIR%.pids"

echo.
echo ====================================================
echo   ADC Node Version — Stop All Services
echo ====================================================
echo.

:: ── 1. Node.js / TypeScript App (port 3000) ──────────────────────────────
echo [1/3] Stopping TypeScript / Node.js app (port 3000)...

set "NODE_PID_FILE=%PIDS_DIR%\node.pid"
if exist "%NODE_PID_FILE%" (
    set /p NODE_PID=<"%NODE_PID_FILE%"
    taskkill /PID !NODE_PID! /T /F >nul 2>&1
    if !ERRORLEVEL! == 0 (
        echo   OK  Node.js process stopped  (PID: !NODE_PID!)
    ) else (
        echo   WARN  PID !NODE_PID! not found — may have already exited
    )
    del "%NODE_PID_FILE%" >nul 2>&1
) else (
    echo   WARN  No PID file found ^(.pids\node.pid^)
    echo         Searching for process on port 3000...
    for /f "tokens=5" %%a in ('netstat -aon ^| findstr ":3000 " ^| findstr "LISTENING"') do (
        set "PORT_PID=%%a"
        if defined PORT_PID (
            taskkill /PID !PORT_PID! /T /F >nul 2>&1
            echo   OK  Killed process on port 3000 ^(PID: !PORT_PID!^)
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

:: Guard: do not stop shared database if Spring Boot is still running on port 3001
netstat -ano 2>nul | findstr ":3001 " | findstr "LISTENING" >nul 2>&1
if !ERRORLEVEL! == 0 (
    echo   WARN  Spring Boot appears to be running on port 3001 and uses this database.
    echo         Stopping postgres now would break it.
    echo         Stop Spring Boot first:  stop-springboot-all.bat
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
echo   ADC Node services stopped.
echo.
echo   To restart:
echo     start-node-all.bat
echo ====================================================
echo.

endlocal
