#!/usr/bin/env bash
# ================================================================
# stop-node.sh — Stop the TypeScript / Node.js app (port 3000)
#
# Usage:
#   bash stop-node.sh
#
# Does NOT stop Docker or Ollama — use bash stop-all.sh for that.
# ================================================================

set -uo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PIDS_DIR="$SCRIPT_DIR/.pids"
PID_FILE="$PIDS_DIR/node.pid"

ok()   { echo -e "  ${GREEN}✓  $1${NC}"; }
warn() { echo -e "  ${YELLOW}⚠  $1${NC}"; }

echo ""
echo -e "${BLUE}${BOLD}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}${BOLD}║      TypeScript App — Stop (port 3000)           ║${NC}"
echo -e "${BLUE}${BOLD}╚══════════════════════════════════════════════════╝${NC}"
echo ""

if [[ ! -f "$PID_FILE" ]]; then
    warn "No PID file found (.pids/node.pid)"
    warn "If the app is running, find its PID with: lsof -ti:3000"
    warn "Then stop it with: kill <PID>"
    echo ""
    exit 0
fi

PID=$(cat "$PID_FILE")

if ! kill -0 "$PID" 2>/dev/null; then
    warn "TypeScript App not running (stale PID: $PID)"
    rm -f "$PID_FILE"
    echo ""
    exit 0
fi

# Graceful stop first
kill "$PID" 2>/dev/null || true
sleep 1

if kill -0 "$PID" 2>/dev/null; then
    kill -9 "$PID" 2>/dev/null || true
    sleep 1
fi

if kill -0 "$PID" 2>/dev/null && command -v taskkill &>/dev/null; then
    taskkill /F /PID "$PID" > /dev/null 2>&1 || true
fi

rm -f "$PID_FILE"
ok "TypeScript App stopped (PID was: $PID)"

echo ""
echo -e "${GREEN}${BOLD}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}${BOLD}║  TypeScript App stopped.                         ║${NC}"
echo -e "${GREEN}${BOLD}║  Ollama + Database are still running.            ║${NC}"
echo -e "${GREEN}${BOLD}║                                                  ║${NC}"
echo -e "${GREEN}${BOLD}║  Start again  →  bash start-node.sh              ║${NC}"
echo -e "${GREEN}${BOLD}║  Stop infra   →  bash stop-all.sh                ║${NC}"
echo -e "${GREEN}${BOLD}╚══════════════════════════════════════════════════╝${NC}"
echo ""
