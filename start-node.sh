#!/usr/bin/env bash
# ================================================================
# start-node.sh — Start the TypeScript / Node.js app (port 3000)
#
# Usage:
#   bash start-node.sh
#
# Prerequisites (must be running first):
#   bash start-all.sh   → starts Docker + Ollama
# ================================================================

set -uo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PIDS_DIR="$SCRIPT_DIR/.pids"
LOGS_DIR="$SCRIPT_DIR/logs"

mkdir -p "$PIDS_DIR" "$LOGS_DIR"

ok()   { echo -e "  ${GREEN}✓  $1${NC}"; }
warn() { echo -e "  ${YELLOW}⚠  $1${NC}"; }

port_responding() { curl -sf --max-time 2 "$1" > /dev/null 2>&1; }
pid_alive() {
  local pid_file="$PIDS_DIR/$1.pid"
  [[ -f "$pid_file" ]] && kill -0 "$(cat "$pid_file")" 2>/dev/null
}

echo ""
echo -e "${BLUE}${BOLD}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}${BOLD}║      TypeScript App — Start (port 3000)          ║${NC}"
echo -e "${BLUE}${BOLD}╚══════════════════════════════════════════════════╝${NC}"
echo ""

# ── Guard: warn if shared services aren't up ─────────────────────────────────
if ! docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^postgres-pgvector$"; then
    warn "Database not running — run: bash start-all.sh first"
fi

if ! port_responding "http://localhost:11434"; then
    warn "Ollama not running — run: bash start-all.sh first"
fi

# ── Check if already running ──────────────────────────────────────────────────
if pid_alive "node"; then
    ok "Already running  PID: $(cat "$PIDS_DIR/node.pid")"
    echo -e "  ${CYAN}UI: http://localhost:3000${NC}"
    echo ""
    exit 0
fi

if port_responding "http://localhost:3000"; then
    ok "Port 3000 already responding (started externally)"
    echo -e "  ${CYAN}UI: http://localhost:3000${NC}"
    echo ""
    exit 0
fi

# ── Start the app ─────────────────────────────────────────────────────────────
cd "$SCRIPT_DIR"
npm start > "$LOGS_DIR/node.log" 2>&1 &
NODE_PID=$!
echo "$NODE_PID" > "$PIDS_DIR/node.pid"

echo -e "  Starting... PID: $NODE_PID"

# Wait up to 12s for port 3000 to respond
for i in $(seq 1 12); do
    sleep 1
    if port_responding "http://localhost:3000"; then
        ok "Ready"
        echo ""
        echo -e "${GREEN}${BOLD}╔══════════════════════════════════════════════════╗${NC}"
        echo -e "${GREEN}${BOLD}║  TypeScript App is running                       ║${NC}"
        echo -e "${GREEN}${BOLD}║                                                  ║${NC}"
        echo -e "${GREEN}${BOLD}║  UI    →  http://localhost:3000                  ║${NC}"
        echo -e "${GREEN}${BOLD}║  Logs  →  tail -f logs/node.log                  ║${NC}"
        echo -e "${GREEN}${BOLD}║  Stop  →  bash stop-node.sh                      ║${NC}"
        echo -e "${GREEN}${BOLD}╚══════════════════════════════════════════════════╝${NC}"
        echo ""
        exit 0
    fi

    if ! kill -0 "$NODE_PID" 2>/dev/null; then
        echo -e "  ${RED}✗  Node.js crashed. Last 5 lines of logs/node.log:${NC}"
        tail -5 "$LOGS_DIR/node.log" 2>/dev/null
        rm -f "$PIDS_DIR/node.pid"
        exit 1
    fi
done

warn "Still starting after 12s — check logs/node.log"
echo -e "  ${CYAN}tail -f $LOGS_DIR/node.log${NC}"
echo ""
