#!/usr/bin/env bash
set -euo pipefail

skill_name="roblox-studio-mcp"
default_repo="SEU_USUARIO/roblox-studio-mcp-skill"
repo="${ROBLOX_STUDIO_MCP_SKILL_REPO:-$default_repo}"
ref="${ROBLOX_STUDIO_MCP_SKILL_REF:-main}"
source_dir="${ROBLOX_STUDIO_MCP_SKILL_SOURCE_DIR:-}"
tmp_dir=""

cleanup() {
  if [ -n "$tmp_dir" ] && [ -d "$tmp_dir" ]; then
    rm -rf "$tmp_dir"
  fi
}
trap cleanup EXIT

resolve_script_dir() {
  local src="${BASH_SOURCE[0]:-$0}"
  local dir
  dir="$(cd -- "$(dirname -- "$src")" >/dev/null 2>&1 && pwd -P)" || return 1
  printf '%s\n' "$dir"
}

resolve_source_dir() {
  if [ -n "$source_dir" ]; then
    if [ ! -f "$source_dir/SKILL.md" ]; then
      printf 'Source dir does not contain SKILL.md: %s\n' "$source_dir" >&2
      exit 1
    fi
    cd "$source_dir" && pwd -P
    return
  fi

  local script_dir=""
  script_dir="$(resolve_script_dir || true)"
  if [ -n "$script_dir" ] && [ -f "$script_dir/skills/$skill_name/SKILL.md" ]; then
    cd "$script_dir/skills/$skill_name" && pwd -P
    return
  fi

  if [ "$repo" = "$default_repo" ]; then
    printf "Set the GitHub repo first. Replace '%s' in install.sh, or set ROBLOX_STUDIO_MCP_SKILL_REPO=owner/repo before running.\n" "$default_repo" >&2
    exit 1
  fi

  command -v curl >/dev/null 2>&1 || { printf 'curl is required.\n' >&2; exit 1; }
  command -v tar >/dev/null 2>&1 || { printf 'tar is required.\n' >&2; exit 1; }

  tmp_dir="$(mktemp -d)"
  local archive_url="https://github.com/$repo/archive/refs/heads/$ref.tar.gz"
  curl -fsSL "$archive_url" | tar -xz -C "$tmp_dir"

  local skill_file
  skill_file="$(find "$tmp_dir" -path "*/skills/$skill_name/SKILL.md" -print -quit)"
  if [ -z "$skill_file" ]; then
    printf 'Could not find skills/%s/SKILL.md inside %s\n' "$skill_name" "$archive_url" >&2
    exit 1
  fi

  dirname "$skill_file"
}

assert_safe_target() {
  local target="$1"
  case "$target" in
    */skills/"$skill_name") ;;
    *)
      printf 'Refusing to install to unexpected target path: %s\n' "$target" >&2
      exit 1
      ;;
  esac
}

install_one() {
  local src="$1"
  local skills_root="$2"
  local label="$3"
  local target="$skills_root/$skill_name"

  assert_safe_target "$target"
  mkdir -p "$skills_root"
  rm -rf "$target"
  mkdir -p "$target"

  (
    cd "$src"
    tar --exclude='__pycache__' --exclude='*.pyc' --exclude='*.pyo' -cf - .
  ) | (
    cd "$target"
    tar -xf -
  )

  printf 'Installed %s for %s: %s\n' "$skill_name" "$label" "$target"
}

home_dir="${HOME:?HOME is not set}"
codex_home="${CODEX_HOME:-$home_dir/.codex}"
resolved_source="$(resolve_source_dir)"

install_one "$resolved_source" "$codex_home/skills" "Codex / Codex CLI"
install_one "$resolved_source" "$home_dir/.agents/skills" "agent-compatible tools"
install_one "$resolved_source" "$home_dir/.claude/skills" "Claude Code CLI/Desktop"
install_one "$resolved_source" "$home_dir/.config/opencode/skills" "OpenCode"
install_one "$resolved_source" "$home_dir/.cursor/skills" "Cursor"

printf '\nStart a new agent session, or restart the app, if the skill is not picked up immediately.\n'
