#!/usr/bin/env bash
# =============================================================================
# Solidity Audit Swarm - Complete Setup
#
# This script prepares EVERYTHING needed to run the audit swarm:
#   1. Checks prerequisites (Docker, Claude Code, Foundry)
#   2. Installs tmux (if missing)
#   3. Enables Claude Code agent teams
#   4. Builds the Docker image with all 14 audit tools
#   5. Creates transparent tool wrappers
#   6. Verifies the full setup
#
# Usage: ./setup.sh
# =============================================================================

set -e

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; BOLD='\033[1m'; NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SYMLINK_DIR="$HOME/.local/bin"
IMAGE="audit-swarm:latest"
STEP=0
TOTAL=6

step() { STEP=$((STEP + 1)); printf "\n${BOLD}[${STEP}/${TOTAL}]${NC} %s\n" "$1"; }
ok()   { printf "  ${GREEN}✓${NC} %s\n" "$1"; }
warn() { printf "  ${YELLOW}!${NC} %s\n" "$1"; }
fail() { printf "  ${RED}✗${NC} %s\n" "$1"; }

# Header
printf "\n${BOLD}╔══════════════════════════════════════════╗${NC}\n"
printf "${BOLD}║    Solidity Audit Swarm — Setup           ║${NC}\n"
printf "${BOLD}╚══════════════════════════════════════════╝${NC}\n\n"

ERRORS=0

# =============================================================================
# Step 1: Check Prerequisites
# =============================================================================
step "Checking prerequisites"

# Docker
if command -v docker &>/dev/null; then
  DOCKER_V=$(docker --version 2>/dev/null | head -1)
  ok "Docker: $DOCKER_V"
else
  fail "Docker is NOT installed"
  echo "    Install: https://docs.docker.com/get-docker/"
  ERRORS=$((ERRORS + 1))
fi

# Docker daemon running
if docker info &>/dev/null; then
  ok "Docker daemon: running"
else
  fail "Docker daemon is NOT running"
  echo "    Start it: sudo systemctl start docker"
  ERRORS=$((ERRORS + 1))
fi

# Claude Code
if command -v claude &>/dev/null; then
  CLAUDE_V=$(claude --version 2>/dev/null | head -1)
  ok "Claude Code: $CLAUDE_V"
else
  fail "Claude Code is NOT installed"
  echo "    Install: npm install -g @anthropic-ai/claude-code"
  ERRORS=$((ERRORS + 1))
fi

# Foundry (forge)
if command -v forge &>/dev/null; then
  FORGE_V=$(forge --version 2>/dev/null | head -1)
  ok "Foundry: $FORGE_V"
else
  fail "Foundry (forge) is NOT installed"
  echo "    Install: curl -L https://foundry.paradigm.xyz | bash && foundryup"
  ERRORS=$((ERRORS + 1))
fi

# Git
if command -v git &>/dev/null; then
  ok "Git: $(git --version 2>/dev/null)"
else
  fail "Git is NOT installed"
  ERRORS=$((ERRORS + 1))
fi

if [ $ERRORS -gt 0 ]; then
  printf "\n${RED}${BOLD}$ERRORS prerequisite(s) missing. Install them and re-run.${NC}\n"
  exit 1
fi

# =============================================================================
# Step 2: Install tmux
# =============================================================================
step "Checking tmux (required for split-pane agent views)"

if command -v tmux &>/dev/null; then
  ok "tmux: $(tmux -V 2>/dev/null)"
else
  warn "tmux not found — installing..."
  if command -v apt-get &>/dev/null; then
    sudo apt-get update -qq && sudo apt-get install -y -qq tmux
  elif command -v brew &>/dev/null; then
    brew install tmux
  elif command -v dnf &>/dev/null; then
    sudo dnf install -y tmux
  elif command -v pacman &>/dev/null; then
    sudo pacman -S --noconfirm tmux
  else
    fail "Cannot auto-install tmux. Install it manually:"
    echo "    macOS: brew install tmux"
    echo "    Ubuntu/Debian: sudo apt install tmux"
    echo "    Fedora: sudo dnf install tmux"
    exit 1
  fi

  if command -v tmux &>/dev/null; then
    ok "tmux installed: $(tmux -V)"
  else
    fail "tmux installation failed"
    exit 1
  fi
fi

# =============================================================================
# Step 3: Configure Claude Code for Agent Teams
# =============================================================================
step "Configuring Claude Code for agent teams"

CLAUDE_SETTINGS="$HOME/.claude/settings.json"
mkdir -p "$HOME/.claude"

if [ -f "$CLAUDE_SETTINGS" ]; then
  # Check if agent teams flag already exists
  if python3 -c "
import json, sys
with open('$CLAUDE_SETTINGS') as f:
    d = json.load(f)
flag = d.get('env', {}).get('CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS', '')
sys.exit(0 if flag == '1' else 1)
" 2>/dev/null; then
    ok "Agent teams: already enabled"
  else
    # Add the flag to existing settings
    python3 -c "
import json
with open('$CLAUDE_SETTINGS') as f:
    d = json.load(f)
if 'env' not in d:
    d['env'] = {}
d['env']['CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS'] = '1'
with open('$CLAUDE_SETTINGS', 'w') as f:
    json.dump(d, f, indent=2)
    f.write('\n')
"
    ok "Agent teams: enabled (added to $CLAUDE_SETTINGS)"
  fi
else
  # Create new settings file with the flag
  cat > "$CLAUDE_SETTINGS" << 'EOF'
{
  "env": {
    "CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS": "1"
  }
}
EOF
  ok "Agent teams: enabled (created $CLAUDE_SETTINGS)"
fi

# =============================================================================
# Step 4: Build Docker Image
# =============================================================================
step "Building Docker image with all audit tools"
printf "  This may take ${YELLOW}15-20 minutes${NC} on first run (cached after that).\n\n"

if docker build -t "$IMAGE" "$SCRIPT_DIR"; then
  ok "Docker image built: $IMAGE"
else
  fail "Docker build failed"
  exit 1
fi

# =============================================================================
# Step 5: Create Tool Wrappers
# =============================================================================
step "Creating transparent tool wrappers in $SYMLINK_DIR"

mkdir -p "$SYMLINK_DIR"

AUDIT_EXEC="${SCRIPT_DIR}/bin/audit-exec"
chmod +x "$AUDIT_EXEC"

TOOLS=(
  slither slither-check-upgradeability solc-select aderyn solhint
  medusa echidna halmos semgrep
  myth pyrometer
  sol2uml surya prettier
)

created=0
skipped=0
for tool in "${TOOLS[@]}"; do
  target="${SYMLINK_DIR}/${tool}"
  if [ -e "$target" ] && [ ! -L "$target" ]; then
    warn "SKIP $tool (real binary exists, not overwriting)"
    skipped=$((skipped + 1))
  else
    ln -sf "$AUDIT_EXEC" "$target"
    ok "$tool → Docker"
    created=$((created + 1))
  fi
done

# Check PATH
if echo "$PATH" | grep -q "$SYMLINK_DIR"; then
  ok "$SYMLINK_DIR is in PATH"
else
  warn "$SYMLINK_DIR is NOT in PATH. Add to your shell profile:"
  echo "    export PATH=\"$SYMLINK_DIR:\$PATH\""
  echo ""
  echo "    # For bash:"
  echo "    echo 'export PATH=\"$SYMLINK_DIR:\$PATH\"' >> ~/.bashrc && source ~/.bashrc"
  echo ""
  echo "    # For zsh:"
  echo "    echo 'export PATH=\"$SYMLINK_DIR:\$PATH\"' >> ~/.zshrc && source ~/.zshrc"
fi

# =============================================================================
# Step 6: Verify Everything
# =============================================================================
step "Verifying setup"

# Test a wrapper
if slither --version &>/dev/null; then
  ok "slither wrapper: $(slither --version 2>/dev/null)"
else
  warn "slither wrapper not responding (Docker may need a moment)"
fi

if aderyn --version &>/dev/null; then
  ok "aderyn wrapper: $(aderyn --version 2>/dev/null)"
else
  warn "aderyn wrapper not responding"
fi

# Check agent file exists
if [ -f "$SCRIPT_DIR/.claude/agents/audit-team.md" ]; then
  ok "Agent config: audit-team.md found"
else
  fail "Agent config: audit-team.md MISSING"
fi

# Check prompts
PROMPTS=("static-analyzer" "fuzz-engineer" "manual-reviewer" "gas-quality")
for p in "${PROMPTS[@]}"; do
  if [ -f "$SCRIPT_DIR/.claude/agents/prompts/${p}.md" ]; then
    ok "Prompt: ${p}.md"
  else
    fail "Prompt: ${p}.md MISSING"
  fi
done

# Check permissions
if [ -f "$SCRIPT_DIR/.claude/settings.json" ]; then
  ok "Permissions: .claude/settings.json configured"
else
  warn "Permissions: .claude/settings.json not found (agents may ask for permission)"
fi

# =============================================================================
# Summary
# =============================================================================
printf "\n${BOLD}╔══════════════════════════════════════════╗${NC}\n"
printf "${BOLD}║           Setup Complete!                 ║${NC}\n"
printf "${BOLD}╚══════════════════════════════════════════╝${NC}\n\n"

printf "  ${BOLD}Docker image:${NC}  $IMAGE\n"
printf "  ${BOLD}Tool wrappers:${NC} ${GREEN}$created created${NC}, ${YELLOW}$skipped skipped${NC}\n"
printf "  ${BOLD}Agent teams:${NC}   enabled\n"
printf "  ${BOLD}tmux:${NC}          $(tmux -V 2>/dev/null)\n"
printf "\n"

printf "${BOLD}How to run an audit:${NC}\n"
printf "\n"
printf "  ${BLUE}# 1. Start a tmux session${NC}\n"
printf "  tmux new -s audit\n"
printf "\n"
printf "  ${BLUE}# 2. Launch the swarm from this repo${NC}\n"
printf "  cd %s\n" "$SCRIPT_DIR"
printf "  claude --agent audit-team \"audit /path/to/your/solidity/project\"\n"
printf "\n"
printf "  ${BLUE}# Example with Damn Vulnerable DeFi:${NC}\n"
printf "  git clone https://github.com/tinchoabbate/damn-vulnerable-defi.git ~/dvdefi\n"
printf "  cd ~/dvdefi && forge build\n"
printf "  cd %s\n" "$SCRIPT_DIR"
printf "  tmux new -s audit\n"
printf "  claude --agent audit-team \"audit ~/dvdefi\"\n"
printf "\n"
printf "  Each agent appears in its own tmux pane.\n"
printf "  Reports are saved in the target project's reports/ directory.\n"
printf "\n"
printf "═══════════════════════════════════════════\n"
