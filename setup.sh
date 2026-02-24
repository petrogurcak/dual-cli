#!/bin/bash
# Add dual-CLI support to an existing project
# Usage: ./setup.sh [project-path]
#
# What it does:
# 1. Renames CLAUDE.md → AGENT.md (if exists)
# 2. Creates CLAUDE.md → AGENT.md symlink
# 3. Creates GEMINI.md → AGENT.md symlink
# 4. Copies sync-mcp.sh and mcp-servers.yaml template

set -euo pipefail

TARGET="${1:-.}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

if [ ! -d "$TARGET" ]; then
    echo "Error: $TARGET is not a directory"
    exit 1
fi

cd "$TARGET"
echo "Setting up dual-CLI in: $(pwd)"

# Step 1: Handle existing CLAUDE.md
if [ -f "CLAUDE.md" ] && [ ! -L "CLAUDE.md" ]; then
    echo "Moving CLAUDE.md → AGENT.md"
    mv CLAUDE.md AGENT.md
elif [ ! -f "AGENT.md" ]; then
    echo "Creating AGENT.md from template"
    cat > AGENT.md << 'MDEOF'
# Project Instructions

Write your shared agent instructions here.

## Rules

- Be concise
- Follow project conventions
MDEOF
fi

# Step 2: Create symlinks
if [ -L "CLAUDE.md" ]; then
    echo "CLAUDE.md symlink already exists"
else
    ln -sf AGENT.md CLAUDE.md
    echo "Created CLAUDE.md → AGENT.md"
fi

if [ -L "GEMINI.md" ]; then
    echo "GEMINI.md symlink already exists"
else
    ln -sf AGENT.md GEMINI.md
    echo "Created GEMINI.md → AGENT.md"
fi

# Step 3: Copy MCP sync tools (if not present)
if [ ! -f "sync-mcp.sh" ]; then
    cp "$SCRIPT_DIR/sync-mcp.sh" ./sync-mcp.sh
    chmod +x sync-mcp.sh
    echo "Copied sync-mcp.sh"
fi

if [ ! -f "mcp-servers.yaml" ]; then
    cp "$SCRIPT_DIR/mcp-servers.yaml" ./mcp-servers.yaml
    echo "Copied mcp-servers.yaml template"
fi

echo ""
echo "Done. Structure:"
echo "  AGENT.md          ← edit this (source of truth)"
echo "  CLAUDE.md         → AGENT.md (symlink)"
echo "  GEMINI.md         → AGENT.md (symlink)"
echo "  mcp-servers.yaml  ← define MCP servers here"
echo "  sync-mcp.sh       ← run to generate .mcp.json + .gemini/settings.json"
