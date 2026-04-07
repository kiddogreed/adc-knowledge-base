#!/usr/bin/env bash
# ================================================================
# stop-springboot.sh — Stop the Spring Boot app only
#
# Does NOT stop Docker or Ollama.
# Those are managed by stop-all.sh
#
# To stop the TypeScript app:  bash stop-node.sh
# ================================================================

set -uo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PIDS_DIR="$SCRIPT_DIR/.pids"
PID_FILE="$PIDS_DIR/springboot.pid"

ok()   { echo -e "  ${GREEN}✓  $1${NC}"; }
warn() { echo -e "  ${YELLOW}⚠  $1${NC}"; }
fail() { echo -e "  ${RED}✗  $1${NC}"; }

echo ""
echo -e "${YELLOW}${BOLD}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${YELLOW}${BOLD}║      Spring Boot App — Stop                      ║${NC}"
echo -e "${YELLOW}${BOLD}╚══════════════════════════════════════════════════╝${NC}"
echo ""

# ── Read PID file ─────────────────────────────────────────────────────────────
if [[ ! -f "$PID_FILE" ]]; then
    warn "No PID file found — Spring Boot may not have been started with start-springboot.sh"

    # Still try to find a Java process on port 3001 as a fallback
    JAVA_PID=$(lsof -ti :3001 2>/dev/null || true)
    if [[ -n "$JAVA_PID" ]]; then
        echo -e "  Found process on port 3001 (PID: $JAVA_PID)"
        kill -15 "$JAVA_PID" 2>/dev/null || true
        sleep 3
        if kill -0 "$JAVA_PID" 2>/dev/null; then
            kill -9 "$JAVA_PID" 2>/dev/null || true
        fi
        ok "Stopped process on port 3001"
    else
        warn "Nothing running on port 3001 — nothing to do"
    fi

    echo ""
    exit 0
fi

SB_PID=$(cat "$PID_FILE")

# ── Check if process is alive ─────────────────────────────────────────────────
if ! kill -0 "$SB_PID" 2>/dev/null; then
    warn "Spring Boot (PID $SB_PID) is not running"
    rm -f "$PID_FILE"
    echo ""
    exit 0
fi

# ── Graceful stop (SIGTERM) ───────────────────────────────────────────────────
echo -e "  Stopping Spring Boot (PID: $SB_PID)..."
kill -15 "$SB_PID" 2>/dev/null || true

for i in $(seq 1 10); do
    sleep 1
    if ! kill -0 "$SB_PID" 2>/dev/null; then
        ok "Stopped (graceful, took ${i}s)"
        rm -f "$PID_FILE"
        break
    fi
done

# ── Force kill if still alive ─────────────────────────────────────────────────
if kill -0 "$SB_PID" 2>/dev/null; then
    warn "Still running — sending SIGKILL"
    kill -9 "$SB_PID" 2>/dev/null || true
    sleep 1
    if ! kill -0 "$SB_PID" 2>/dev/null; then
        ok "Stopped (forced)"
        rm -f "$PID_FILE"
    else
        fail "Could not stop PID $SB_PID"
        echo ""
        echo -e "  Try manually: ${CYAN}kill -9 $SB_PID${NC}"
        exit 1
    fi
fi

# ── Kill Maven child processes too (mvn spring-boot:run spawns children) ──────
pkill -P "$SB_PID" 2>/dev/null || true

# ── Windows fallback ──────────────────────────────────────────────────────────
if command -v taskkill &>/dev/null 2>&1; then
    taskkill /F /PID "$SB_PID" /T > /dev/null 2>&1 || true
fi

echo ""
echo -e "${GREEN}${BOLD}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}${BOLD}║  Spring Boot App stopped                         ║${NC}"
echo -e "${GREEN}${BOLD}║                                                  ║${NC}"
echo -e "${GREEN}${BOLD}║  TypeScript App + Database + Ollama still up     ║${NC}"
echo -e "${GREEN}${BOLD}║  Stop TypeScript  →  bash stop-node.sh           ║${NC}"
echo -e "${GREEN}${BOLD}║  Stop infra       →  bash stop-all.sh            ║${NC}"
echo -e "${GREEN}${BOLD}╚══════════════════════════════════════════════════╝${NC}"
echo ""
