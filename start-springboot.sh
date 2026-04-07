#!/usr/bin/env bash
# ================================================================
# start-springboot.sh — Start the Spring Boot app (port 3001)
#
# Usage:
#   bash start-springboot.sh            → start via Maven (mvn spring-boot:run)
#   bash start-springboot.sh --intellij → skip (use when running from IntelliJ)
#
# Prerequisites (must be running first):
#   bash start-all.sh   → starts Docker + Ollama
#
# Note: Spring Boot takes ~15-20s to start on first run.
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
SB_DIR="$SCRIPT_DIR/springboot-rag"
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

INTELLIJ_MODE=false
[[ "${1:-}" == "--intellij" ]] && INTELLIJ_MODE=true

echo ""
echo -e "${BLUE}${BOLD}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}${BOLD}║      Spring Boot App — Start (port 3001)         ║${NC}"
echo -e "${BLUE}${BOLD}╚══════════════════════════════════════════════════╝${NC}"
echo ""

# ── Guard: springboot-rag folder must exist ───────────────────────────────────
if [[ ! -d "$SB_DIR" ]]; then
    echo -e "  ${RED}✗  springboot-rag/ folder not found at:${NC}"
    echo -e "     $SB_DIR"
    echo ""
    echo -e "  Follow ${CYAN}springbootReplication.md${NC} to build the project first."
    echo ""
    exit 1
fi

# ── IntelliJ mode: just print instructions ────────────────────────────────────
if [[ "$INTELLIJ_MODE" == true ]]; then
    echo -e "  ${YELLOW}IntelliJ mode — start the app from the IDE:${NC}"
    echo ""
    echo -e "  1. Open IntelliJ IDEA"
    echo -e "  2. Open springboot-rag/ as a project"
    echo -e "  3. Click the green Run button on RagApplication.java"
    echo -e "  4. Wait for: 'Started RagApplication in X seconds'"
    echo -e "  5. Open: http://localhost:3001"
    echo ""
    echo -e "  ${YELLOW}status.sh will detect it automatically once it's running.${NC}"
    echo ""
    exit 0
fi

# ── Guard: warn if shared services aren't up ─────────────────────────────────
if ! docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^postgres-pgvector$"; then
    warn "Database not running — run: bash start-all.sh first"
fi

if ! port_responding "http://localhost:11434"; then
    warn "Ollama not running — run: bash start-all.sh first"
fi

# ── Check if already running ──────────────────────────────────────────────────
if pid_alive "springboot"; then
    ok "Already running  PID: $(cat "$PIDS_DIR/springboot.pid")"
    echo -e "  ${CYAN}UI: http://localhost:3001${NC}"
    echo ""
    exit 0
fi

if port_responding "http://localhost:3001"; then
    ok "Port 3001 already responding (started externally / IntelliJ)"
    echo -e "  ${CYAN}UI: http://localhost:3001${NC}"
    echo ""
    exit 0
fi

# ── Check Maven is available ──────────────────────────────────────────────────
if ! command -v mvn &>/dev/null; then
    echo -e "  ${RED}✗  mvn not found on PATH.${NC}"
    echo ""
    echo -e "  Options:"
    echo -e "    1. Install Maven: https://maven.apache.org/download.cgi"
    echo -e "    2. Or run from IntelliJ: bash start-springboot.sh --intellij"
    echo ""
    exit 1
fi

# ── Start Spring Boot via Maven ───────────────────────────────────────────────
cd "$SB_DIR"
mvn spring-boot:run > "$LOGS_DIR/springboot.log" 2>&1 &
SB_PID=$!
echo "$SB_PID" > "$PIDS_DIR/springboot.pid"

echo -e "  Starting... PID: $SB_PID"
echo -e "  ${YELLOW}⏳ Spring Boot takes ~15-20s to start...${NC}"

# Wait up to 60s for port 3001 to respond
for i in $(seq 1 60); do
    sleep 1
    if port_responding "http://localhost:3001"; then
        ok "Ready (took ${i}s)"
        echo ""
        echo -e "${GREEN}${BOLD}╔══════════════════════════════════════════════════╗${NC}"
        echo -e "${GREEN}${BOLD}║  Spring Boot App is running                      ║${NC}"
        echo -e "${GREEN}${BOLD}║                                                  ║${NC}"
        echo -e "${GREEN}${BOLD}║  UI    →  http://localhost:3001                  ║${NC}"
        echo -e "${GREEN}${BOLD}║  Logs  →  tail -f logs/springboot.log            ║${NC}"
        echo -e "${GREEN}${BOLD}║  Stop  →  bash stop-springboot.sh                ║${NC}"
        echo -e "${GREEN}${BOLD}╚══════════════════════════════════════════════════╝${NC}"
        echo ""
        exit 0
    fi

    if ! kill -0 "$SB_PID" 2>/dev/null; then
        echo -e "  ${RED}✗  Spring Boot crashed. Last 10 lines of logs/springboot.log:${NC}"
        tail -10 "$LOGS_DIR/springboot.log" 2>/dev/null
        rm -f "$PIDS_DIR/springboot.pid"
        exit 1
    fi

    # Print a dot every 5s so you know it's still working
    if (( i % 5 == 0 )); then
        echo -e "  ${YELLOW}...still starting (${i}s)${NC}"
    fi
done

warn "Still not responding after 60s — check logs/springboot.log"
echo -e "  ${CYAN}tail -f $LOGS_DIR/springboot.log${NC}"
echo ""
