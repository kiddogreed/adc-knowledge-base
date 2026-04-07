#!/usr/bin/env bash
# ================================================================
# stop-all.sh — Stop shared infrastructure (Ollama + Database)
#
# Usage:
#   bash stop-all.sh           → stop Ollama + Docker database
#   bash stop-all.sh --keep-db → stop Ollama only, leave Docker running
#
# What it stops:
#   1. Ollama              (by saved PID; taskkill fallback on Windows)
#   2. PostgreSQL Docker   (docker stop — skipped with --keep-db)
#
# Each app has its own stop script:
#   bash stop-node.sh        → stop TypeScript app
#   bash stop-springboot.sh  → stop Spring Boot app
# ================================================================

set -uo pipefail

# ── Colours ──────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

# ── Paths ────────────────────────────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PIDS_DIR="$SCRIPT_DIR/.pids"

# ── Flags ────────────────────────────────────────────────────────────────────
KEEP_DB=false
[[ "${1:-}" == "--keep-db" ]] && KEEP_DB=true

# ── Helpers ──────────────────────────────────────────────────────────────────
section() { echo -e "\n${CYAN}${BOLD}▶ $1${NC}"; }
ok()      { echo -e "  ${GREEN}✓  $1${NC}"; }
warn()    { echo -e "  ${YELLOW}⚠  $1${NC}"; }

# Attempts a graceful kill, then force-kill, then taskkill (Windows fallback)
kill_pid() {
    local pid=$1
    local name=$2

    # Graceful SIGTERM first
    kill "$pid" 2>/dev/null || true
    sleep 1

    if kill -0 "$pid" 2>/dev/null; then
        # Still alive — SIGKILL
        kill -9 "$pid" 2>/dev/null || true
        sleep 1
    fi

    if kill -0 "$pid" 2>/dev/null; then
        # Still alive on Windows — use taskkill
        if command -v taskkill &>/dev/null; then
            taskkill /F /PID "$pid" > /dev/null 2>&1 || true
            ok "Force-killed $name via taskkill (PID: $pid)"
        else
            warn "Could not kill $name (PID: $pid) — try manually"
        fi
    else
        ok "Stopped $name (PID: $pid)"
    fi
}

# Stops a service tracked by a .pid file
stop_by_pid_file() {
    local display_name=$1   # e.g. "Spring Boot"
    local pid_key=$2        # e.g. "springboot" → reads .pids/springboot.pid

    section "$display_name"
    local pid_file="$PIDS_DIR/$pid_key.pid"

    if [[ ! -f "$pid_file" ]]; then
        warn "No PID file found (.pids/$pid_key.pid)"
        warn "Was it started with start-all.sh? If not, stop it manually."
        return
    fi

    local pid
    pid=$(cat "$pid_file")

    if kill -0 "$pid" 2>/dev/null; then
        kill_pid "$pid" "$display_name"
    else
        warn "$display_name not running (stale PID: $pid)"
    fi

    rm -f "$pid_file"
}

# ── Header ───────────────────────────────────────────────────────────────────
echo ""
echo -e "${BLUE}${BOLD}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}${BOLD}║   ADC Knowledge Base — Stop Shared Services     ║${NC}"
echo -e "${BLUE}${BOLD}╚══════════════════════════════════════════════════╝${NC}"

# ════════════════════════════════════════════════════════════════════════════
# 1. Ollama
# ════════════════════════════════════════════════════════════════════════════
section "Ollama (port 11434)"

OLLAMA_PID_FILE="$PIDS_DIR/ollama.pid"

if [[ -f "$OLLAMA_PID_FILE" ]]; then
    pid=$(cat "$OLLAMA_PID_FILE")
    if kill -0 "$pid" 2>/dev/null; then
        kill_pid "$pid" "Ollama"
    else
        warn "Ollama not running (stale PID: $pid)"
        # Try taskkill by name as fallback (covers Ollama started outside this script)
        if command -v taskkill &>/dev/null; then
            taskkill /F /IM ollama.exe > /dev/null 2>&1 \
                && ok "Killed ollama.exe process (Windows fallback)" \
                || true
        fi
    fi
    rm -f "$OLLAMA_PID_FILE"
else
    warn "No PID file found for Ollama"
    # Still try to kill by process name on Windows
    if command -v taskkill &>/dev/null; then
        taskkill /F /IM ollama.exe > /dev/null 2>&1 \
            && ok "Killed ollama.exe by process name (Windows)" \
            || warn "ollama.exe not found in running processes"
    fi
fi

# ════════════════════════════════════════════════════════════════════════════
# 2. PostgreSQL Docker
# ════════════════════════════════════════════════════════════════════════════
section "PostgreSQL (Docker)"

if [[ "$KEEP_DB" == true ]]; then
    warn "Skipped — database kept running (--keep-db flag)"
else
    if docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^postgres-pgvector$"; then
        docker stop postgres-pgvector > /dev/null
        ok "Container 'postgres-pgvector' stopped"
    else
        warn "Container was not running"
    fi
fi

# ════════════════════════════════════════════════════════════════════════════
# Summary
# ════════════════════════════════════════════════════════════════════════════
echo ""
echo -e "${GREEN}${BOLD}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}${BOLD}║  Shared services stopped.                        ║${NC}"
if [[ "$KEEP_DB" == true ]]; then
echo -e "${GREEN}${BOLD}║  Database still running (--keep-db)              ║${NC}"
fi
echo -e "${GREEN}${BOLD}║                                                  ║${NC}"
echo -e "${GREEN}${BOLD}║  App scripts:                                    ║${NC}"
echo -e "${GREEN}${BOLD}║    bash stop-node.sh        → stop TypeScript    ║${NC}"
echo -e "${GREEN}${BOLD}║    bash stop-springboot.sh  → stop Spring Boot   ║${NC}"
echo -e "${GREEN}${BOLD}║                                                  ║${NC}"
echo -e "${GREEN}${BOLD}║  Start again  →  bash start-all.sh               ║${NC}"
echo -e "${GREEN}${BOLD}╚══════════════════════════════════════════════════╝${NC}"
echo ""
