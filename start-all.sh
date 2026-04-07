#!/usr/bin/env bash
# ================================================================
# start-all.sh — Start shared infrastructure (Database + Ollama)
#
# Usage:
#   bash start-all.sh   → start shared infrastructure only
#
# What it starts:
#   1. PostgreSQL + pgvector  (Docker container — port 5433)
#   2. Ollama                 (AI embedding + chat  — port 11434)
#
# Apps have their own dedicated scripts:
#   bash start-node.sh        → TypeScript app  (port 3000)
#   bash start-springboot.sh  → Spring Boot app (port 3001)
#
# PIDs are saved in .pids/ so stop scripts can cleanly shut down.
# Logs are written to logs/ folder.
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
LOGS_DIR="$SCRIPT_DIR/logs"

mkdir -p "$PIDS_DIR" "$LOGS_DIR"

TOTAL=2

# ── Helpers ──────────────────────────────────────────────────────────────────
step() { echo -e "\n${CYAN}${BOLD}[$1/$TOTAL] $2${NC}"; }
ok()   { echo -e "  ${GREEN}✓  $1${NC}"; }
warn() { echo -e "  ${YELLOW}⚠  $1${NC}"; }
err()  { echo -e "  ${RED}✗  $1${NC}"; exit 1; }

# Returns 0 if an HTTP endpoint is responding
port_responding() { curl -sf "$1" > /dev/null 2>&1; }

# Returns 0 if a saved PID file exists AND the process is still alive
pid_alive() {
  local pid_file="$PIDS_DIR/$1.pid"
  [[ -f "$pid_file" ]] && kill -0 "$(cat "$pid_file")" 2>/dev/null
}

# ── Header ───────────────────────────────────────────────────────────────────
echo ""
echo -e "${BLUE}${BOLD}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}${BOLD}║   ADC Knowledge Base — Start Shared Services    ║${NC}"
echo -e "${BLUE}${BOLD}╚══════════════════════════════════════════════════╝${NC}"

# ════════════════════════════════════════════════════════════════════════════
# 1. PostgreSQL + pgvector (Docker)
# ════════════════════════════════════════════════════════════════════════════
step 1 "PostgreSQL + pgvector (Docker)"

if docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^postgres-pgvector$"; then
    ok "Already running"
elif docker ps -a --format '{{.Names}}' 2>/dev/null | grep -q "^postgres-pgvector$"; then
    docker start postgres-pgvector > /dev/null
    ok "Container restarted"
else
    echo ""
    echo -e "  ${RED}✗  Container 'postgres-pgvector' does not exist.${NC}"
    echo -e "     Create it first:"
    echo ""
    echo -e "     docker run -d --name postgres-pgvector \\"
    echo -e "       -e POSTGRES_USER=postgres \\"
    echo -e "       -e POSTGRES_PASSWORD=Russelle0 \\"
    echo -e "       -e POSTGRES_DB=adc_db \\"
    echo -e "       -p 5433:5432 \\"
    echo -e "       pgvector/pgvector:pg17"
    echo ""
    exit 1
fi

# ════════════════════════════════════════════════════════════════════════════
# 2. Ollama
# ════════════════════════════════════════════════════════════════════════════
step 2 "Ollama (AI — port 11434)"

if port_responding "http://localhost:11434"; then
    ok "Already running on port 11434"
else
    ollama serve > "$LOGS_DIR/ollama.log" 2>&1 &
    OLLAMA_PID=$!
    echo "$OLLAMA_PID" > "$PIDS_DIR/ollama.pid"

    # Give Ollama 3s to start, then verify
    sleep 3
    if kill -0 "$OLLAMA_PID" 2>/dev/null; then
        ok "Started  PID: $OLLAMA_PID  →  logs/ollama.log"
    else
        echo -e "  ${RED}✗  Ollama failed to start. Check logs/ollama.log${NC}"
        cat "$LOGS_DIR/ollama.log" 2>/dev/null | tail -5
        exit 1
    fi
fi

# ════════════════════════════════════════════════════════════════════════════
# Summary
# ════════════════════════════════════════════════════════════════════════════
echo ""
echo -e "${GREEN}${BOLD}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}${BOLD}║  Shared services ready                           ║${NC}"
echo -e "${GREEN}${BOLD}║                                                  ║${NC}"
echo -e "${GREEN}${BOLD}║  Ollama API  →  http://localhost:11434           ║${NC}"
echo -e "${GREEN}${BOLD}║  Database    →  localhost:5433                   ║${NC}"
echo -e "${GREEN}${BOLD}║                                                  ║${NC}"
echo -e "${GREEN}${BOLD}║  Next — start the app you want to work on:       ║${NC}"
echo -e "${GREEN}${BOLD}║    bash start-node.sh        (TypeScript :3000)  ║${NC}"
echo -e "${GREEN}${BOLD}║    bash start-springboot.sh  (Spring Boot :3001) ║${NC}"
echo -e "${GREEN}${BOLD}║                                                  ║${NC}"
echo -e "${GREEN}${BOLD}║  Status  →  bash status.sh                       ║${NC}"
echo -e "${GREEN}${BOLD}║  Stop    →  bash stop-all.sh                     ║${NC}"
echo -e "${GREEN}${BOLD}╚══════════════════════════════════════════════════╝${NC}"
echo ""
