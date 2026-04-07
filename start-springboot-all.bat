@echo off
:: ================================================================
:: start-springboot-all.bat — Start ADC Spring Boot version (all services)
::
:: Starts in order:
::   1. PostgreSQL Docker  (postgres-pgvector, port 5433)
::   2. Ollama             (port 11434)
::   3. Spring Boot app    (port 3001)  via mvn spring-boot:run
::
:: Prerequisites:
::   - Maven (mvn) must be on PATH
::   - springboot-rag\ folder must exist in this directory
::
:: For Node ADC — use: start-node-all.bat
:: ================================================================

setlocal EnableDelayedExpansion
set "SCRIPT_DIR=%~dp0"
set "PIDS_DIR=%SCRIPT_DIR%.pids"
set "LOGS_DIR=%SCRIPT_DIR%logs"
set "SB_DIR=%SCRIPT_DIR%springboot-rag"

if not exist "%PIDS_DIR%" mkdir "%PIDS_DIR%"
if not exist "%LOGS_DIR%" mkdir "%LOGS_DIR%"

echo.
echo ====================================================
echo   ADC Spring Boot Version — Start All Services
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

:: ── Guard: springboot-rag folder must exist ───────────────────────────────
if not exist "%SB_DIR%\" (
    echo   ERROR  springboot-rag\ folder not found.
    echo          Follow springbootReplication.md to build the project first.
    echo.
    goto :end
)

:: ── Guard: Maven must be available ────────────────────────────────────────
where mvn >nul 2>&1
if !ERRORLEVEL! NEQ 0 (
    echo   ERROR  mvn not found on PATH.
    echo          Install Maven: https://maven.apache.org/download.cgi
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
            goto :start_sb
        )
        echo   OK  Started Ollama  ^(check logs\ollama.log^)
    )
)

:start_sb
:: ── 3. Spring Boot App (port 3001) ───────────────────────────────────────
echo.
echo [3/3] Starting Spring Boot app (port 3001)...
echo   NOTE  Spring Boot takes ~15-20s to start...

:: Check via netstat — reliable even before HTTP is serving
netstat -ano 2>nul | findstr ":3001 " | findstr "LISTENING" >nul 2>&1
if !ERRORLEVEL! == 0 (
    for /f "tokens=5" %%p in ('netstat -aon 2^>nul ^| findstr ":3001 " ^| findstr "LISTENING"') do (
        echo   OK  Already running on port 3001  ^(PID: %%p^)
    )
    goto :ready
)

:: Clean up any stale PID file
set "SB_PID_FILE=%PIDS_DIR%\springboot.pid"
if exist "%SB_PID_FILE%" del "%SB_PID_FILE%" >nul 2>&1

:: Use cmd /c to ensure stdout/stderr redirect works correctly
start /B "" cmd /c "cd /d !SB_DIR! && mvn spring-boot:run 1>!LOGS_DIR!\springboot.log 2>&1"

echo   Starting... ^(waiting up to 60s for port 3001^)...
set /a TRIES=0
:loop_sb
timeout /T 5 /NOBREAK >nul
set /a TRIES+=5
netstat -ano 2>nul | findstr ":3001 " | findstr "LISTENING" >nul 2>&1
if !ERRORLEVEL! == 0 (
    :: Capture PID from the port — more reliable than wmic process name
    for /f "tokens=5" %%p in ('netstat -aon 2^>nul ^| findstr ":3001 " ^| findstr "LISTENING"') do (
        echo %%p>"%PIDS_DIR%\springboot.pid"
        echo   OK  Spring Boot ready  ^(PID: %%p^)
    )
    goto :ready
)
if !TRIES! GEQ 60 (
    echo   WARN  Still not responding after 60s — check logs\springboot.log
    goto :summary
)
echo   ...still starting ^(!TRIES!s^)...
goto :loop_sb

:ready
echo   OK  Spring Boot app ready

:summary
echo.
echo ====================================================
echo   ADC Spring Boot services started.
echo.
echo   UI      ^>  http://localhost:3001
echo   Logs    ^>  logs\springboot.log
echo   Stop    ^>  stop-springboot-all.bat
echo ====================================================
echo.

:end
endlocal
