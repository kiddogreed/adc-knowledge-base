@echo off
:: ================================================================
:: start-node-all.bat — Start ADC Node version (all services)
::
:: Starts in order:
::   1. PostgreSQL Docker  (postgres-pgvector, port 5433)
::   2. Ollama             (port 11434)
::   3. TypeScript / Node.js app  (port 3000)
::
:: For Spring Boot ADC — use: start-springboot-all.bat
:: ================================================================

setlocal EnableDelayedExpansion
set "SCRIPT_DIR=%~dp0"
set "PIDS_DIR=%SCRIPT_DIR%.pids"
set "LOGS_DIR=%SCRIPT_DIR%logs"

if not exist "%PIDS_DIR%" mkdir "%PIDS_DIR%"
if not exist "%LOGS_DIR%" mkdir "%LOGS_DIR%"

echo.
echo ====================================================
echo   ADC Node Version — Start All Services
echo ====================================================
echo.

:: ── Guard: Docker Desktop must be running ─────────────────────────────────
docker ps >nul 2>&1
if !ERRORLEVEL! NEQ 0 (
    echo   ERROR  Docker Desktop is not running or not reachable.
    echo          Start Docker Desktop from the Start menu and wait for the
    echo          whale icon in the system tray to stop animating, then retry.
    echo.
    goto :end
)

:: ── 1. PostgreSQL Docker container ───────────────────────────────────────
echo [1/3] Starting PostgreSQL Docker container (postgres-pgvector, port 5433)...

docker ps --format "{{.Names}}" 2>nul | findstr /x "postgres-pgvector" >nul 2>&1
if !ERRORLEVEL! == 0 (
    echo   OK  Already running
) else (
    docker ps -a --format "{{.Names}}" 2>nul | findstr /x "postgres-pgvector" >nul 2>&1
    if !ERRORLEVEL! == 0 (
        docker start postgres-pgvector >nul 2>&1
        echo   OK  Container restarted
    ) else (
        echo   ERROR  Container 'postgres-pgvector' does not exist.
        echo          Create it first:
        echo.
        echo    docker run -d --name postgres-pgvector ^
        echo      -e POSTGRES_USER=postgres ^
        echo      -e POSTGRES_PASSWORD=Russelle0 ^
        echo      -e POSTGRES_DB=adc_db ^
        echo      -p 5433:5432 ^
        echo      pgvector/pgvector:pg17
        echo.
        goto :end
    )
)

:: ── 2. Ollama (port 11434) ────────────────────────────────────────────────
echo.
echo [2/3] Starting Ollama (port 11434)...

curl -sf --max-time 2 http://localhost:11434 >nul 2>&1
if !ERRORLEVEL! == 0 (
    echo   OK  Already running on port 11434  ^(Windows tray or prior start^)
) else (
    :: Check if tray app is running but server is not responding
    tasklist 2>nul | findstr /i "ollama app" >nul 2>&1
    if !ERRORLEVEL! == 0 (
        echo   WARN  Ollama tray app is running but port 11434 is not responding.
        echo         Right-click the Ollama icon in the system tray and restart it.
        echo         Waiting 5s then continuing...
        timeout /T 5 /NOBREAK >nul
    ) else (
        :: Tray not running — start Ollama manually
        start /B "" cmd /c "ollama serve 1>!LOGS_DIR!\ollama.log 2>&1"
        timeout /T 2 /NOBREAK >nul
        :: Save PID from the port after it binds
        for /f "tokens=5" %%p in ('netstat -aon 2^>nul ^| findstr ":11434 " ^| findstr "LISTENING"') do (
            echo %%p>"!PIDS_DIR!\ollama.pid"
            echo   OK  Started Ollama  ^(PID: %%p^)
            goto :start_node
        )
        echo   OK  Started Ollama  ^(check logs\ollama.log^)
    )
)

:start_node
:: ── 3. TypeScript / Node.js App (port 3000) ──────────────────────────────
echo.
echo [3/3] Starting TypeScript / Node.js app (port 3000)...

:: Check via netstat — reliable even before HTTP is serving
netstat -ano 2>nul | findstr ":3000 " | findstr "LISTENING" >nul 2>&1
if !ERRORLEVEL! == 0 (
    for /f "tokens=5" %%p in ('netstat -aon 2^>nul ^| findstr ":3000 " ^| findstr "LISTENING"') do (
        echo   OK  Already running on port 3000  ^(PID: %%p^)
    )
    goto :ready
)

:: Clean up any stale PID file
if exist "%NODE_PID_FILE%" del "%NODE_PID_FILE%" >nul 2>&1

cd /d "%SCRIPT_DIR%"
:: Use cmd /c to ensure stdout/stderr redirect works correctly
start /B "" cmd /c "npm start 1>!LOGS_DIR!\node.log 2>&1"

echo   Starting... ^(waiting up to 15s for port 3000^)...
set /a TRIES=0
:loop_node
timeout /T 1 /NOBREAK >nul
set /a TRIES+=1
netstat -ano 2>nul | findstr ":3000 " | findstr "LISTENING" >nul 2>&1
if !ERRORLEVEL! == 0 (
    :: Capture PID from the port — more reliable than wmic process name
    for /f "tokens=5" %%p in ('netstat -aon 2^>nul ^| findstr ":3000 " ^| findstr "LISTENING"') do (
        echo %%p>"%PIDS_DIR%\node.pid"
        echo   OK  Node app ready  ^(PID: %%p^)
    )
    goto :ready
)
if !TRIES! GEQ 15 (
    echo   WARN  Still not responding after 15s — check logs\node.log
    goto :summary
)
goto :loop_node

:summary
echo.
echo ====================================================
echo   ADC Node services started.
echo.
echo   UI      ^>  http://localhost:3000
echo   Logs    ^>  logs\node.log
echo   Stop    ^>  stop-node-all.bat
echo ====================================================
echo.

:end
endlocal
