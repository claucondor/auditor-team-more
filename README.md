# Solidity Audit Swarm

**A coordinated team of AI agents for comprehensive smart contract security auditing.**

---

## What Is This?

A portable toolkit of AI agents that work as a team (swarm) to audit Solidity smart contracts. This repo contains **only the agent configs and Docker toolbox** — you point it at any Solidity project and the swarm does the rest.

4 specialized agents run in parallel inside tmux split panes:

```
┌─────────────────────────┬─────────────────────────┐
│  STATIC ANALYZER        │  MANUAL REVIEWER        │
│  Slither, Aderyn,       │  Business logic,        │
│  Semgrep, 4naly3er      │  access control, math   │
├─────────────────────────┼─────────────────────────┤
│  GAS & QUALITY          │  FUZZ ENGINEER          │
│  Gas profiling,         │  Foundry tests, PoCs,   │
│  storage layout, UML    │  Echidna, Halmos        │
└─────────────────────────┴─────────────────────────┘
         LEAD ORCHESTRATOR (coordinates + consolidates)
```

The **Lead** coordinates, deduplicates findings, and writes the final report. It also writes a **Retrospective** documenting what worked, what failed, and suggestions for improving the swarm — so you can iterate on the team config over time.

## Prerequisites

Before running `setup.sh`, you need these 3 things installed:

| Tool | Install |
|------|---------|
| **Docker** | [docs.docker.com/get-docker](https://docs.docker.com/get-docker/) |
| **Claude Code** | `npm install -g @anthropic-ai/claude-code` |
| **Foundry** | `curl -L https://foundry.paradigm.xyz \| bash && foundryup` |

Everything else (tmux, audit tools, Claude Code config) is handled by the setup script.

## Setup (one-time, ~15 minutes)

```bash
# 1. Clone this repo
git clone <repo-url> ~/audit-swarm
cd ~/audit-swarm

# 2. Run the setup — does EVERYTHING
./setup.sh
```

The setup script:
- Checks all prerequisites (Docker, Claude Code, Foundry, Git)
- Installs tmux if missing
- Enables Claude Code agent teams in your global settings
- Builds the Docker image with all 14 audit tools (~8GB)
- Creates transparent tool wrappers in `~/.local/bin/`
- Verifies the full setup and prints next steps

After setup, when Claude (or you) runs `slither .`, it executes inside Docker automatically. No audit tools installed on your machine.

## Usage

The swarm runs on Claude Code. There are **3 ways** to authenticate — pick whichever you have:

| Method | What you need | Command | Cost |
|--------|--------------|---------|------|
| **API Key** | `ANTHROPIC_API_KEY` from [console.anthropic.com](https://console.anthropic.com) | `claude` | Pay per token |
| **Subscription** | Claude Max or Claude Pro subscription | `claude` | Fixed monthly fee |
| **GLM** | API key from [z.ai](https://z.ai) | `glm` | Pay per token (cheaper) |

### Option A: Anthropic (API Key or Subscription)

Claude Code handles authentication internally. On first run it will prompt you to log in with your Anthropic account or enter an API key — no environment variables needed.

```bash
tmux new -s audit
cd ~/audit-swarm
claude --agent audit-team "audit /path/to/your/solidity/project"
```

### Option B: GLM (cheaper alternative)

Uses GLM models via a compatible API proxy. **No Anthropic API key needed** — only a z.ai key.

1. Get your API key at [z.ai](https://z.ai)
2. Add this alias to your `~/.bashrc` or `~/.zshrc`:

```bash
alias glm='ANTHROPIC_BASE_URL="https://api.z.ai/api/anthropic" \
  ANTHROPIC_AUTH_TOKEN="your-z-ai-key-here" \
  API_TIMEOUT_MS="3000000" \
  ANTHROPIC_DEFAULT_HAIKU_MODEL="glm-4.5-air" \
  ANTHROPIC_DEFAULT_SONNET_MODEL="glm-4.7" \
  ANTHROPIC_DEFAULT_OPUS_MODEL="glm-5" \
  claude'
```

3. Reload your shell: `source ~/.bashrc`
4. Run:

```bash
tmux new -s audit
cd ~/audit-swarm
glm --agent audit-team "audit /path/to/your/solidity/project"
```

All three methods use the exact same agent configs — the swarm doesn't care which LLM backend powers it.

Each agent appears in its own tmux pane. You can watch them work in real-time.

### Example with Damn Vulnerable DeFi

```bash
git clone https://github.com/tinchoabbate/damn-vulnerable-defi.git ~/dvdefi
cd ~/dvdefi && forge build    # make sure it compiles

tmux new -s audit
cd ~/audit-swarm

# Pick your method:
claude --agent audit-team "audit ~/dvdefi"   # Anthropic API key or subscription
glm --agent audit-team "audit ~/dvdefi"      # GLM (cheaper)
```

### Reports

Reports are saved in the **target project's** `reports/` directory (not in this repo):

```
~/dvdefi/reports/
  audit-report.md       # Full human-readable report
  audit-report.json     # Machine-readable for CI/CD
  static-analysis-report.md
  fuzz-testing-report.md
  gas-quality-report.md
```

## Architecture

### Execution Flow

```
Time -->
|--- static-analyzer ---|
|--- manual-reviewer ---|---> fuzz-engineer -->|
|--- gas-quality    ----|                      |
                                               v
                                    Lead consolidates
                                    + writes report
                                    + writes retrospective
```

1. **Static Analyzer**, **Manual Reviewer**, and **Gas Quality** start in parallel
2. **Fuzz Engineer** starts after static + manual finish (receives their findings to write targeted PoCs)
3. **Lead** consolidates, deduplicates, generates final report + retrospective

### The Retrospective

Every audit report includes a **Swarm Retrospective** section documenting:
- Which tools succeeded/failed and why
- Which agents hit walls or blockers
- Time each agent took
- Suggestions for improving prompts, adding tools, or changing the workflow
- Quality assessment of each agent's output

This lets you **iterate on the swarm config** — refine prompts, add tools, adjust the workflow based on real data.

## Docker Toolbox (14 tools)

All tools run inside Docker via transparent wrappers. You don't need to install anything except Docker and Foundry.

| Tier | Tool | Version | Purpose |
|------|------|---------|---------|
| Core | Foundry | 1.5.1 | Testing, compilation (runs locally) |
| Core | Slither | 0.11.5 | Static analysis |
| Core | Aderyn | 0.1.9 | Static analysis (Rust) |
| Core | Solhint | 6.0.3 | Linting |
| Deep | Semgrep | 1.151.0 | Pattern-based analysis |
| Deep | Halmos | 0.1.13 | Symbolic testing |
| Deep | Medusa | 1.5.0 | Coverage-guided fuzzing |
| Deep | Echidna | 2.3.1 | Property-based fuzzing |
| Specialized | Mythril | 0.24.8 | Symbolic execution |
| Specialized | Pyrometer | 0.2.0 | Range analysis |
| Aux | sol2uml | 2.5.25 | UML diagram generation |
| Aux | surya | 0.4.13 | Call graphs, inheritance trees |
| Aux | prettier | 3.8.1 | Code formatting |
| Aux | 4naly3er | latest | Gas/low-severity findings |

## Project Structure

```
audit-swarm/
├── .claude/
│   ├── CLAUDE.md                        # Project instructions for Claude
│   └── agents/
│       ├── audit-team.md                # Lead orchestrator agent
│       └── prompts/
│           ├── static-analyzer.md       # Static analysis agent prompt
│           ├── fuzz-engineer.md         # Fuzz testing agent prompt
│           ├── manual-reviewer.md       # Manual review agent prompt
│           └── gas-quality.md           # Gas & quality agent prompt
├── bin/
│   └── audit-exec                       # Transparent Docker wrapper
├── Dockerfile                           # All tools pre-installed (8GB)
├── docker-entrypoint.sh                 # Container entry point
├── docker-compose.yml                   # Multi-service config
├── setup-docker.sh                      # Build image + create symlinks
├── setup.sh                             # Native install (alternative)
└── README.md
```

## Customization

### Modifying Agent Behavior

Each agent's instructions live in `.claude/agents/prompts/`. Edit them to:

- Add project-specific context or known issues
- Adjust severity classification criteria
- Focus on specific vulnerability classes
- Change output format
- Add or remove tools

### Adding New Tools

1. Add the install command to `Dockerfile`
2. Rebuild: `docker build -t audit-swarm .`
3. Add a symlink in `setup-docker.sh` TOOLS array
4. Update the relevant agent prompt to use the new tool

### Changing Team Composition

Edit `.claude/agents/audit-team.md` to:
- Add/remove agents
- Change which agents run in parallel vs sequentially
- Modify the consolidation rules
- Adjust the retrospective criteria

## Severity Classification

| Severity | Criteria |
|----------|----------|
| **Critical** | Direct loss of funds with no preconditions. Exploitable by anyone. |
| **High** | Significant fund loss under realistic conditions. |
| **Medium** | Conditional loss, griefing, DoS, or value leakage under unlikely conditions. |
| **Low** | No direct fund risk. Bad practices or edge-case issues. |
| **Informational** | Code quality, documentation, or style suggestions. |
| **Gas** | Optimization opportunities that reduce gas costs. |

## Troubleshooting

### Teammates not appearing in tmux
- Make sure you started `tmux new -s audit` BEFORE launching claude
- Claude auto-detects tmux and uses split panes

### Tools not found
- Run `./setup-docker.sh` to rebuild the Docker image and create symlinks
- Verify `~/.local/bin` is in your PATH

### Docker image too large
- The full image is ~8GB. This is expected (Go, Rust, Python, Node toolchains + all tools)
- Use `docker system prune` to clean build cache if disk is tight

### Permission Model (read-only audit)

The swarm is configured to **never modify source code**. Permissions are defined in `.claude/settings.json`:

**Allowed (no prompts):**
- Read any file (source, tests, configs, docs)
- Write to `reports/` and `test/audit/` only
- Run all 14 audit tools (slither, forge, aderyn, etc.)
- Git read commands (rev-parse, log, diff, status)

**Denied (hard block):**
- Write/Edit to `src/`, `contracts/`, `lib/`, `script/`, `scripts/`
- Destructive commands (`rm`, `git push`, `git commit`, `git reset`)

This means agents can read everything, run all tools, write reports and fuzz tests, but **cannot touch the project's source code**. No `--dangerously-skip-permissions` needed.

## Contributing

1. Fork the repository
2. Modify the relevant prompt file in `.claude/agents/prompts/`
3. Test against Damn Vulnerable DeFi: `claude --agent audit-team "audit ~/dvdefi"`
4. Check the retrospective section to see if your changes improved results
5. Submit a PR with before/after comparison

---

Built with [Claude Code](https://claude.ai/claude-code) agent teams.
