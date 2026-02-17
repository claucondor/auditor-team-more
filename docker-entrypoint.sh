#!/usr/bin/env bash
# Solidity Audit Swarm - Docker Entrypoint
# Verifies tool availability and starts the shell

GREEN='\033[0;32m'; RED='\033[0;31m'; YELLOW='\033[1;33m'
BOLD='\033[1m'; NC='\033[0m'

check() {
  local name="$1" cmd="$2"
  if command -v "$cmd" &>/dev/null; then
    local ver
    ver=$($cmd --version 2>/dev/null | head -1 || echo "ok")
    printf "  ${GREEN}%-20s${NC} %s\n" "$name" "$ver"
  else
    printf "  ${RED}%-20s${NC} %s\n" "$name" "not found"
  fi
}

# Only show banner on interactive shell
if [ -t 1 ]; then
  echo ""
  printf "${BOLD}Solidity Audit Swarm${NC}\n"
  echo "========================================="
  printf "${BOLD}Tier 1 - Core:${NC}\n"
  check "Foundry"      "forge"
  check "Slither"      "slither"
  check "solc-select"  "solc-select"
  check "Aderyn"       "aderyn"
  check "Solhint"      "solhint"
  printf "${BOLD}Tier 2 - Deep:${NC}\n"
  check "Medusa"       "medusa"
  check "Echidna"      "echidna"
  check "Halmos"       "halmos"
  check "Semgrep"      "semgrep"
  printf "${BOLD}Tier 3 - Specialized:${NC}\n"
  check "Mythril"      "myth"
  check "Pyrometer"    "pyrometer"
  printf "${BOLD}Auxiliary:${NC}\n"
  check "sol2uml"      "sol2uml"
  check "Surya"        "surya"
  check "Prettier"     "prettier"
  [ -d "$HOME/.audit-tools/4naly3er" ] \
    && printf "  ${GREEN}%-20s${NC} installed\n" "4naly3er" \
    || printf "  ${RED}%-20s${NC} not found\n" "4naly3er"
  echo "========================================="
  echo ""
  printf "Mount your project: ${YELLOW}docker run -it -v \$(pwd):/audit audit-swarm${NC}\n"
  printf "Run full audit:     ${YELLOW}claude --agent audit-team \"audit .\"${NC}\n"
  echo ""
fi

exec "$@"
