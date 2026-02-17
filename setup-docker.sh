#!/usr/bin/env bash
# =============================================================================
# Solidity Audit Swarm - Docker Setup
#
# Builds the Docker image and creates wrapper scripts so Claude Code
# can run audit tools transparently via Docker.
#
# Usage: ./setup-docker.sh [--symlink-dir /usr/local/bin]
# =============================================================================

set -e

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; BOLD='\033[1m'; NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SYMLINK_DIR="$HOME/.local/bin"
IMAGE="audit-swarm:latest"

# Parse args
for arg in "$@"; do
  case "$arg" in
    --symlink-dir=*) SYMLINK_DIR="${arg#*=}" ;;
    --help|-h)
      echo "Usage: $0 [--symlink-dir=DIR]"
      echo "  Default symlink dir: ~/.local/bin"
      exit 0
      ;;
  esac
done

# All tools that get a wrapper
TOOLS=(
  # Tier 1
  slither
  slither-check-upgradeability
  solc-select
  aderyn
  solhint
  # Tier 2
  medusa
  echidna
  halmos
  semgrep
  # Tier 3
  myth
  pyrometer
  # Auxiliary
  sol2uml
  surya
  prettier
)

# NOTE: forge/foundry NOT included - it's assumed to be installed locally
# since developers use it for compilation and testing outside of audits too.

printf "\n${BOLD}Solidity Audit Swarm - Docker Setup${NC}\n"
echo "==========================================="

# -- Step 1: Build Docker image -----------------------------------------------
printf "\n${BLUE}[1/3]${NC} Building Docker image...\n"
printf "  This may take 10-15 minutes on first run.\n\n"

docker build -t "$IMAGE" "$SCRIPT_DIR"

if [ $? -eq 0 ]; then
  printf "\n${GREEN}[OK]${NC} Image built: ${IMAGE}\n"
else
  printf "\n${RED}[ERR]${NC} Docker build failed.\n"
  exit 1
fi

# -- Step 2: Create wrapper symlinks ------------------------------------------
printf "\n${BLUE}[2/3]${NC} Creating tool wrappers in ${SYMLINK_DIR}...\n"
mkdir -p "$SYMLINK_DIR"

AUDIT_EXEC="${SCRIPT_DIR}/bin/audit-exec"
chmod +x "$AUDIT_EXEC"

created=0
skipped=0
for tool in "${TOOLS[@]}"; do
  target="${SYMLINK_DIR}/${tool}"
  if [ -e "$target" ] && [ ! -L "$target" ]; then
    printf "  ${YELLOW}SKIP${NC} %-30s (real binary exists, not overwriting)\n" "$tool"
    skipped=$((skipped + 1))
  else
    ln -sf "$AUDIT_EXEC" "$target"
    printf "  ${GREEN}OK${NC}   %-30s -> audit-exec (docker)\n" "$tool"
    created=$((created + 1))
  fi
done

# -- Step 3: Verify PATH ------------------------------------------------------
printf "\n${BLUE}[3/3]${NC} Checking PATH...\n"
if echo "$PATH" | grep -q "$SYMLINK_DIR"; then
  printf "  ${GREEN}OK${NC} ${SYMLINK_DIR} is in PATH\n"
else
  printf "  ${YELLOW}WARN${NC} Add to your shell profile:\n"
  printf "    export PATH=\"${SYMLINK_DIR}:\$PATH\"\n"
fi

# -- Summary -------------------------------------------------------------------
echo ""
echo "==========================================="
printf "${BOLD}Setup Complete${NC}\n"
echo "==========================================="
printf "  Image:    ${GREEN}${IMAGE}${NC}\n"
printf "  Wrappers: ${GREEN}${created} created${NC}, ${YELLOW}${skipped} skipped${NC}\n"
printf "  Location: ${SYMLINK_DIR}/\n"
echo ""
printf "${BOLD}How it works:${NC}\n"
echo "  When Claude Code (or you) runs 'slither .', it transparently"
echo "  executes inside the Docker container with all tools available."
echo ""
printf "${BOLD}Test it:${NC}\n"
echo "  slither --version"
echo "  aderyn --version"
echo "  semgrep --version"
echo ""
printf "${BOLD}Run a full audit:${NC}\n"
echo "  cd /path/to/your/solidity/project"
echo "  claude --agent audit-team \"audit .\""
echo ""
echo "==========================================="
