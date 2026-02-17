# =============================================================================
# Solidity Audit Swarm - Docker Image
# All security auditing tools pre-installed and ready to use.
#
# Build:  docker build -t audit-swarm .
# Run:    docker run -it -v $(pwd)/project:/audit audit-swarm
# =============================================================================

FROM ubuntu:22.04 AS base

ENV DEBIAN_FRONTEND=noninteractive
ENV HOME=/root
ENV PATH="${HOME}/.foundry/bin:${HOME}/.cyfrin/bin:${HOME}/.local/bin:${HOME}/go/bin:/usr/local/go/bin:${HOME}/.cargo/bin:${PATH}"

# -- System packages ----------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    ca-certificates \
    curl \
    git \
    graphviz \
    jq \
    libssl-dev \
    pkg-config \
    python3 \
    python3-dev \
    python3-pip \
    python3-venv \
    software-properties-common \
    unzip \
    wget \
    && rm -rf /var/lib/apt/lists/*

# -- Node.js 22 LTS ----------------------------------------------------------
RUN curl -fsSL https://deb.nodesource.com/setup_22.x | bash - \
    && apt-get install -y nodejs \
    && rm -rf /var/lib/apt/lists/*

# -- Rust ---------------------------------------------------------------------
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y

# -- Go 1.22 ------------------------------------------------------------------
RUN curl -fsSL https://go.dev/dl/go1.22.5.linux-amd64.tar.gz | tar -C /usr/local -xzf -

# =============================================================================
# Tier 1 - Core Tools
# =============================================================================

# Foundry (forge, cast, anvil, chisel)
RUN curl -L https://foundry.paradigm.xyz | bash \
    && ${HOME}/.foundry/bin/foundryup

# Slither + solc-select
RUN pip3 install --no-cache-dir \
    slither-analyzer \
    solc-select \
    && solc-select install 0.8.28 \
    && solc-select use 0.8.28

# Aderyn (Cyfrin) - install via cargo since cyfrinup URL changed
RUN cargo install aderyn || true

# Solhint
RUN npm install -g solhint

# =============================================================================
# Tier 2 - Deep Analysis
# =============================================================================

# Semgrep
RUN pip3 install --no-cache-dir semgrep

# Halmos (symbolic testing)
RUN pip3 install --no-cache-dir halmos

# Medusa (coverage-guided fuzzer) - asset names: medusa-linux-x64.tar.gz
RUN MEDUSA_URL=$(curl -s https://api.github.com/repos/crytic/medusa/releases/latest \
      | jq -r '.assets[] | select(.name | test("linux-x64\\.tar\\.gz$")) | .browser_download_url' \
      | head -1) && \
    if [ -n "$MEDUSA_URL" ] && [ "$MEDUSA_URL" != "null" ]; then \
      mkdir -p /tmp/medusa && \
      curl -sL "$MEDUSA_URL" -o /tmp/medusa/medusa.tar.gz && \
      tar -xzf /tmp/medusa/medusa.tar.gz -C /tmp/medusa && \
      find /tmp/medusa -name "medusa" -type f -exec mv {} /usr/local/bin/medusa \; && \
      chmod +x /usr/local/bin/medusa && \
      rm -rf /tmp/medusa; \
    fi

# Echidna (coverage-guided fuzzer) - asset names: echidna-*-x86_64-linux.tar.gz
RUN ECHIDNA_URL=$(curl -s https://api.github.com/repos/crytic/echidna/releases/latest \
      | jq -r '.assets[] | select(.name | test("x86_64-linux\\.tar\\.gz$")) | .browser_download_url' \
      | head -1) && \
    if [ -n "$ECHIDNA_URL" ] && [ "$ECHIDNA_URL" != "null" ]; then \
      mkdir -p /tmp/echidna && \
      curl -sL "$ECHIDNA_URL" -o /tmp/echidna/echidna.tar.gz && \
      tar -xzf /tmp/echidna/echidna.tar.gz -C /tmp/echidna && \
      find /tmp/echidna -name "echidna" -type f -exec mv {} /usr/local/bin/echidna \; && \
      chmod +x /usr/local/bin/echidna && \
      rm -rf /tmp/echidna; \
    fi

# =============================================================================
# Tier 3 - Specialized
# =============================================================================

# Mythril (symbolic execution)
RUN pip3 install --no-cache-dir mythril || true

# Pyrometer (range analysis) - must install from GitHub (crates.io is lib-only)
RUN cargo install --git https://github.com/nascentxyz/pyrometer || true

# =============================================================================
# Auxiliary Tools
# =============================================================================

# Visualization and reporting
RUN npm install -g sol2uml surya prettier prettier-plugin-solidity

# 4naly3er (gas/low-severity findings)
RUN git clone https://github.com/Picodes/4naly3er.git ${HOME}/.audit-tools/4naly3er \
    && cd ${HOME}/.audit-tools/4naly3er \
    && npm install --legacy-peer-deps

# =============================================================================
# Workspace setup
# =============================================================================

# Default Solhint config
RUN echo '{ "extends": "solhint:recommended" }' > ${HOME}/.solhint.json

# Create working directory
RUN mkdir -p /audit/reports
WORKDIR /audit

# Copy agent configuration
COPY .claude/ /audit/.claude/

# Verification script
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
RUN chmod +x /usr/local/bin/docker-entrypoint.sh

ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
CMD ["bash"]
