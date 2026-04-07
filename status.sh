#!/usr/bin/env bash
# ================================================================
# status.sh — Check the live status of all ADC services
# Usage: bash status.sh
# ================================================================

set -uo pipefail

# ── Colours ──────────────────────────────────────────────────────────────────
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
MUTED='\033[2m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PIDS_DIR="$SCRIPT_DIR/.pids"

# ── Helpers ──────────────────────────────────────────────────────────────────
up()      { echo -e "  ${GREEN}${BOLD}● RUNNING${NC}   $1"; }
down()    { echo -e "  ${RED}${BOLD}○ STOPPED${NC}   $1"; }
waiting() { echo -e "  ${YELLOW}${BOLD}◌ STARTING${NC}  $1"; }

check_http() {
    local url=$1
    local timeout=2
    curl -sf --max-time "$timeout" "$url" > /dev/null 2>&1
}

pid_alive() {
    local pid_file="$PIDS_DIR/$1.pid"
    [[ -f "$pid_file" ]] && kill -0 "$(cat "$pid_file")" 2>/dev/null
}

get_pid() {
    local pid_file="$PIDS_DIR/$1.pid"
    [[ -f "$pid_file" ]] && cat "$pid_file" || echo "—"
}

# ── Header ───────────────────────────────────────────────────────────────────
echo ""
echo -e "${BLUE}${BOLD}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}${BOLD}║      ADC Knowledge Base — Service Status         ║${NC}"
echo -e "${BLUE}${BOLD}╚══════════════════════════════════════════════════╝${NC}"
echo ""

# ════════════════════════════════════════════════════════════════════════════
# 1. PostgreSQL (Docker)
# ════════════════════════════════════════════════════════════════════════════
echo -e "${CYAN}${BOLD}PostgreSQL + pgvector (Docker)${NC}"
if docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^postgres-pgvector$"; then
    DOCKER_STATUS=$(docker inspect --format='{{.State.Status}}' postgres-pgvector 2>/dev/null)
    up "localhost:5433  [container: postgres-pgvector — $DOCKER_STATUS]"
elif docker ps -a --format '{{.Names}}' 2>/dev/null | grep -q "^postgres-pgvector$"; then
    down "Container exists but is stopped  →  run: docker start postgres-pgvector"
else
    down "Container does not exist  →  see README.md for setup"
fi

echo ""

# ════════════════════════════════════════════════════════════════════════════
# 2. Ollama
# ════════════════════════════════════════════════════════════════════════════
echo -e "${CYAN}${BOLD}Ollama (AI models)${NC}"
if check_http "http://localhost:11434"; then
    PID_INFO=""
    pid_alive "ollama" && PID_INFO="  PID: $(get_pid ollama)"
    # List loaded models
    MODELS=$(ollama list 2>/dev/null | tail -n +2 | awk '{print $1}' | tr '\n' '  ' || echo "unknown")
    up "http://localhost:11434$PID_INFO"
    echo -e "  ${MUTED}models: $MODELS${NC}"
else
    down "Not running  →  run: ollama serve"
fi

echo ""

# ════════════════════════════════════════════════════════════════════════════
# 3. TypeScript Node.js App
# ════════════════════════════════════════════════════════════════════════════
echo -e "${CYAN}${BOLD}TypeScript App (Node.js)${NC}"
if check_http "http://localhost:3000"; then
    PID_INFO=""
    pid_alive "node" && PID_INFO="  PID: $(get_pid node)"
    up "http://localhost:3000$PID_INFO"
elif pid_alive "node"; then
    waiting "Process alive (PID: $(get_pid node)) but port 3000 not yet responding"
else
    down "Not running  →  run: bash start-node.sh"
fi

echo ""

# ════════════════════════════════════════════════════════════════════════════
# 4. Spring Boot App
# ════════════════════════════════════════════════════════════════════════════
echo -e "${CYAN}${BOLD}Spring Boot App${NC}"
if [[ ! -d "$SCRIPT_DIR/springboot-rag" ]]; then
    echo -e "  ${YELLOW}—  Not built yet  →  follow springbootReplication.md${NC}"
elif check_http "http://localhost:3001"; then
    PID_INFO=""
    pid_alive "springboot" && PID_INFO="  PID: $(get_pid springboot)"
    up "http://localhost:3001$PID_INFO"
elif pid_alive "springboot"; then
    waiting "Starting up (PID: $(get_pid springboot)) — Spring Boot takes ~15s"
    echo -e "  ${MUTED}tail -f logs/springboot.log${NC}"
else
    down "Not running  →  run: bash start-springboot.sh  or start from IntelliJ IDEA"
fi

echo ""

# ════════════════════════════════════════════════════════════════════════════
# Quick links
# ════════════════════════════════════════════════════════════════════════════
echo -e "${BLUE}${BOLD}─────────────────────────────────────────────────${NC}"
echo -e "  ${BOLD}Infra         ${NC}→  bash start-all.sh        /  bash stop-all.sh"
echo -e "  ${BOLD}TypeScript    ${NC}→  bash start-node.sh        /  bash stop-node.sh"
echo -e "  ${BOLD}Spring Boot   ${NC}→  bash start-springboot.sh  /  bash stop-springboot.sh"
echo -e "  ${BOLD}Node logs     ${NC}→  tail -f logs/node.log"
echo -e "  ${BOLD}Spring logs   ${NC}→  tail -f logs/springboot.log"
echo ""
