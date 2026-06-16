#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd -P)"
fixture_home="$(mktemp -d)"

cleanup() {
  rm -rf "$fixture_home"
}
trap cleanup EXIT

HOME="$fixture_home" CODEX_HOME="$fixture_home/custom-codex-home" bash "$repo_root/install.sh" >/tmp/roblox-studio-mcp-install-smoke.log

test -f "$fixture_home/custom-codex-home/skills/roblox-studio-mcp/SKILL.md"
test -f "$fixture_home/.agents/skills/roblox-studio-mcp/SKILL.md"
test -f "$fixture_home/.claude/skills/roblox-studio-mcp/SKILL.md"
test -f "$fixture_home/.config/opencode/skills/roblox-studio-mcp/SKILL.md"
test -f "$fixture_home/.cursor/skills/roblox-studio-mcp/SKILL.md"

if find "$fixture_home" \( -name '*.pyc' -o -name '__pycache__' \) -print -quit | grep -q .; then
  echo "Installer copied Python bytecode files" >&2
  exit 1
fi

echo "bash install smoke passed"
