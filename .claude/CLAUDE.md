# Solidity Audit Swarm

## What This Is
A portable toolkit of AI agents for smart contract security auditing. This repo contains ONLY the agent configs and Docker setup. Projects to audit are external — you point the swarm at any Solidity project directory.

## Quick Start

```bash
# 1. One-time setup: build Docker image with all tools
./setup-docker.sh

# 2. Start a tmux session (required for split-pane agent views)
tmux new -s audit

# 3. Run the audit from this repo directory
claude --agent audit-team "audit /path/to/your/solidity/project"
```

Each agent appears in its own tmux pane. Reports are saved in the TARGET project's `reports/` directory, not here.

## Available Agents

### Full Audit (recommended)
```bash
claude --agent audit-team "audit /path/to/project"
```
Launches the complete swarm: static analysis + manual review + fuzz testing + gas analysis.

### Individual Agents (via prompt files)
The prompt files in `.claude/agents/prompts/` can also be used as standalone instructions for a single Claude session if you only need one type of analysis.

## Severity Guide
- **Critical:** Direct fund loss, no preconditions. Exploitable by anyone.
- **High:** Significant fund loss under realistic conditions.
- **Medium:** Conditional fund loss, griefing, DoS, or value leakage under unlikely but possible conditions.
- **Low:** No direct fund risk. Bad practices that could contribute to future vulnerabilities.
- **Informational:** Code quality suggestions with no security impact.
- **Gas:** Optimization opportunities that reduce gas costs.

## Docker Toolbox

All 14 audit tools run inside Docker via transparent wrappers. When Claude (or you) runs `slither .`, it executes inside the container automatically.

### Tool Tiers
- **Tier 1 (Core):** Foundry, Slither, Aderyn, Solhint
- **Tier 2 (Deep):** Semgrep, Halmos, Medusa, Echidna
- **Tier 3 (Specialized):** Mythril, Pyrometer
- **Auxiliary:** sol2uml, surya, prettier, 4naly3er

## Project Structure
```
.claude/
  agents/
    audit-team.md          # Lead orchestrator agent
    prompts/
      static-analyzer.md   # Static analysis agent prompt
      fuzz-engineer.md     # Fuzz testing agent prompt
      manual-reviewer.md   # Manual review agent prompt
      gas-quality.md       # Gas & quality agent prompt
bin/
  audit-exec               # Docker wrapper script
Dockerfile                 # All tools pre-installed
setup-docker.sh            # Build image + create tool symlinks
```

## Conventions
- All file paths in findings must be relative to the target project root
- Line numbers must reference exact source locations
- Findings must include impact, description, and recommendation
- Gas savings must include estimated gas saved per call
- Never fabricate or exaggerate findings
- Reports go in the TARGET project's `reports/` directory
