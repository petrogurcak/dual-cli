#!/bin/bash
# Sync MCP server config from mcp-servers.yaml to both Claude Code and Gemini CLI formats
# Usage: ./sync-mcp.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
YAML_FILE="$SCRIPT_DIR/mcp-servers.yaml"

if ! command -v python3 &>/dev/null; then
    echo "Error: python3 required"
    exit 1
fi

python3 << 'PYEOF'
import json
import re
import sys
import os

script_dir = os.path.dirname(os.path.abspath("__file__"))
yaml_path = os.environ.get("YAML_FILE", "mcp-servers.yaml")

# Minimal YAML parser (no pyyaml dependency) — handles our simple format
with open(yaml_path) as f:
    content = f.read()

servers = {}
current_server = None
current_key = None
in_args = False
args_list = []

for line in content.split("\n"):
    stripped = line.strip()
    if stripped.startswith("#") or not stripped:
        continue

    # Server name (2-space indent under servers:)
    if line.startswith("  ") and not line.startswith("    ") and stripped.endswith(":") and stripped != "servers:":
        if current_server and in_args:
            servers[current_server]["args"] = args_list
        current_server = stripped.rstrip(":")
        servers[current_server] = {}
        in_args = False
        args_list = []
        continue

    # Server properties (4-space indent)
    if line.startswith("    ") and not line.startswith("      "):
        if current_server and in_args and current_key == "args":
            servers[current_server]["args"] = args_list
            in_args = False
            args_list = []

        if ":" in stripped:
            key, _, value = stripped.partition(":")
            key = key.strip()
            value = value.strip()
            current_key = key
            if value:
                servers[current_server][key] = value
            elif key == "args":
                in_args = True
                args_list = []

    # Args list items (6-space indent, starts with -)
    if line.startswith("      ") and stripped.startswith("- ") and in_args:
        val = stripped[2:].strip().strip('"').strip("'")
        args_list.append(val)

# Flush last server's args
if current_server and in_args:
    servers[current_server]["args"] = args_list

if not servers:
    print("Error: No servers found in YAML", file=sys.stderr)
    sys.exit(1)

# Generate Claude Code .mcp.json
claude_config = {"mcpServers": {}}
for name, config in servers.items():
    claude_config["mcpServers"][name] = {
        "command": config.get("command", ""),
        "args": config.get("args", [])
    }

script_dir_actual = os.path.dirname(os.path.abspath(yaml_path))

claude_path = os.path.join(script_dir_actual, ".mcp.json")
with open(claude_path, "w") as f:
    json.dump(claude_config, f, indent=2)
    f.write("\n")
print(f"Claude Code: {claude_path}")

# Generate Gemini CLI .gemini/settings.json
gemini_dir = os.path.join(script_dir_actual, ".gemini")
os.makedirs(gemini_dir, exist_ok=True)

gemini_config = {"mcpServers": {}}
for name, config in servers.items():
    gemini_config["mcpServers"][name] = {
        "command": config.get("command", ""),
        "args": config.get("args", [])
    }

gemini_path = os.path.join(gemini_dir, "settings.json")
with open(gemini_path, "w") as f:
    json.dump(gemini_config, f, indent=2)
    f.write("\n")
print(f"Gemini CLI:  {gemini_path}")

print(f"\nSynced {len(servers)} server(s): {', '.join(servers.keys())}")
PYEOF
