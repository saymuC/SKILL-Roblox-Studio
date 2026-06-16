---
name: roblox-studio-mcp
description: Use when Codex needs to connect to Roblox Studio through StudioMCP, inspect a live Roblox place, search/read/edit Luau scripts, diagnose MCP connection issues, or verify Roblox Studio changes via MCP tools.
---

# Roblox Studio MCP

## Core Rule

Prefer callable Roblox MCP tools when they are exposed in the active tool list. If they are not exposed, use the bundled `scripts/roblox_mcp_probe.py` client or the same newline-delimited JSON-RPC pattern manually.

Do not assume standard `Content-Length` MCP framing. The observed `StudioMCP.exe` accepts one JSON-RPC object per line on stdio.

## Connection Workflow

1. Search for exposed tools first:
   - Use tool discovery for `Roblox Studio MCP`, `Roblox_Studio`, `search_game_tree`, `script_read`, or `StudioMCP`.
   - If native tools appear, call them directly.

2. If tools are not exposed, locate the local proxy:
   - Prefer `%LOCALAPPDATA%\Roblox\mcp.bat`.
   - Fallback: inspect `~/.codex/config.toml` for `[mcp_servers.Roblox_Studio]`.
   - Confirm with `StudioMCP.exe --help`; this is read-only.

3. Start the proxy with `cmd.exe /c "%LOCALAPPDATA%\Roblox\mcp.bat"` on Windows.

4. Send newline-delimited JSON-RPC:

```json
{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"codex","version":"0.1"}}}
{"jsonrpc":"2.0","method":"notifications/initialized","params":{}}
{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}
```

5. Then call tools with:

```json
{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"list_roblox_studios","arguments":{}}}
```

## Fast Probe

Use the helper when starting from scratch:

```powershell
py scripts/roblox_mcp_probe.py --probe
py scripts/roblox_mcp_probe.py --list-tools
py scripts/roblox_mcp_probe.py --call search_game_tree --args-json '{"head_limit":50,"max_depth":2}'
```

`--probe` initializes the proxy, lists read-only tools, calls `list_roblox_studios`, and tries a tiny `search_game_tree`.

## Connection Recovery Playbook

Use this sequence when the user says Roblox Studio MCP is enabled, but Codex still cannot call Roblox tools directly.

### 1. Native MCP tools are not exposed

Symptom:

- Tool discovery for `Roblox Studio MCP`, `Roblox_Studio`, `StudioMCP`, `script_read`, `search_game_tree`, or `execute_luau` returns no callable tools.

Meaning:

- Codex does not have the Roblox MCP tools loaded in the active tool list, even though the local Roblox MCP installation may exist.

Recovery:

1. Do not stop at the missing native tools.
2. Fall back to `scripts/roblox_mcp_probe.py`.
3. Use the helper from the skill directory or with an absolute path:

```powershell
py "$env:USERPROFILE\.agents\skills\roblox-studio-mcp\scripts\roblox_mcp_probe.py" --probe
py "$env:USERPROFILE\.agents\skills\roblox-studio-mcp\scripts\roblox_mcp_probe.py" --list-tools
```

If the current workspace path is unavailable or invalid, run the helper from a neutral writable directory such as `C:\tmp`.

### 2. Proxy exists, but no Studio is connected

Symptom:

```json
{"studios":[]}
```

or calls fail with:

```text
Unable to find an active Studio instance
```

Meaning:

- `StudioMCP.exe` or the MCP proxy can start, but it cannot see an active Roblox Studio place.
- Common causes: Studio is closed, the place is not open, Assistant/MCP is not enabled in Studio, or the bridge process was not started yet.

Recovery:

1. Confirm the user has Roblox Studio open with the target place loaded.
2. Confirm MCP/Assistant is enabled in Roblox Studio settings.
3. Confirm the local launcher exists:

```powershell
Test-Path "$env:LOCALAPPDATA\Roblox\mcp.bat"
```

4. Start the bridge hidden:

```powershell
Start-Process -FilePath "cmd.exe" -ArgumentList "/c", "$env:LOCALAPPDATA\Roblox\mcp.bat" -WindowStyle Hidden -PassThru
```

5. Retry:

```powershell
py "$env:USERPROFILE\.agents\skills\roblox-studio-mcp\scripts\roblox_mcp_probe.py" --call list_roblox_studios --args-json '{}'
```

Success looks like a non-empty `studios` array, for example:

```json
{"studios":[{"id":"...","name":"Universo de Anime"}]}
```

If multiple studios appear, use `set_active_studio` only after selecting the intended `studio_id`.

### 3. Standard MCP framing fails

Symptom:

- Manual JSON-RPC attempts using `Content-Length` framing fail, hang, or produce errors such as `OSError: [Errno 22] Invalid argument`.

Meaning:

- This Roblox Studio MCP bridge has been observed accepting newline-delimited JSON-RPC objects on stdio, not standard `Content-Length` MCP framing.

Recovery:

- Use `roblox_mcp_probe.py`, which already speaks the observed newline-delimited JSON-RPC format.
- If writing a manual client, send one JSON-RPC object per line:

```json
{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"codex","version":"0.1"}}}
{"jsonrpc":"2.0","method":"notifications/initialized","params":{}}
{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}
```

### 4. Calling tools through the helper

Common calls:

```powershell
py "$env:USERPROFILE\.agents\skills\roblox-studio-mcp\scripts\roblox_mcp_probe.py" --call search_game_tree --args-json '{"head_limit":50,"max_depth":2}'
py "$env:USERPROFILE\.agents\skills\roblox-studio-mcp\scripts\roblox_mcp_probe.py" --call script_read --args-json '{"target_file":"StarterGui.Menu_GUI.MenuLogica"}'
py "$env:USERPROFILE\.agents\skills\roblox-studio-mcp\scripts\roblox_mcp_probe.py" --call get_console_output --args-json '{}'
```

When PowerShell or the calling shell strips JSON quotes, escape the inner quotes:

```powershell
py "$env:USERPROFILE\.agents\skills\roblox-studio-mcp\scripts\roblox_mcp_probe.py" --call search_game_tree --args-json '{\"path\":\"StarterGui\"}'
```

For complex JSON, Unicode text, or multi-edit payloads, prefer inline Python so quoting is reliable. Use the same `RobloxMCP` helper class, append the skill `scripts` directory to `sys.path`, call `initialize()`, call `list_tools()`, then call `call_tool(id, tool_name, args)`. Print responses with `text_content(...)` and set `PYTHONIOENCODING=utf-8` in PowerShell when output can include non-ASCII text.

Use this robust inline Python pattern for live Studio work. It retries Studio discovery, sets an active Studio when needed, and avoids stale "no active Studio" failures:

```powershell
$env:PYTHONIOENCODING='utf-8'
@'
import json, os, sys, time

home = os.environ.get("USERPROFILE") or os.path.expanduser("~")
candidate_skill_dirs = [
    os.environ.get("CLAUDE_SKILL_DIR"),
    os.path.join(os.environ.get("CODEX_HOME", os.path.join(home, ".codex")), "skills", "roblox-studio-mcp"),
    os.path.join(home, ".agents", "skills", "roblox-studio-mcp"),
    os.path.join(home, ".claude", "skills", "roblox-studio-mcp"),
    os.path.join(home, ".config", "opencode", "skills", "roblox-studio-mcp"),
    os.path.join(home, ".cursor", "skills", "roblox-studio-mcp"),
]
skill_dir = next(
    (path for path in candidate_skill_dirs if path and os.path.exists(os.path.join(path, "scripts", "roblox_mcp_probe.py"))),
    None,
)
if not skill_dir:
    raise SystemExit("Could not locate roblox-studio-mcp skill directory")
sys.path.insert(0, os.path.join(skill_dir, "scripts"))
from roblox_mcp_probe import RobloxMCP, text_content

def ensure_active(mcp):
    for attempt in range(1, 12):
        raw = text_content(mcp.call_tool(100 + attempt, 'list_roblox_studios', {}))
        try:
            studios = json.loads(raw).get('studios') or []
        except Exception:
            studios = []
        if studios:
            active = next((s for s in studios if s.get('active')), studios[0])
            if not active.get('active'):
                print(text_content(mcp.call_tool(200 + attempt, 'set_active_studio', {'studio_id': active['id']})))
                time.sleep(1)
            return True
        time.sleep(3)
    return False

mcp = RobloxMCP(timeout=60)
try:
    mcp.initialize()
    mcp.list_tools()
    if not ensure_active(mcp):
        raise SystemExit('NO_ACTIVE_STUDIO')
    print(text_content(mcp.call_tool(300, 'script_read', {'target_file': 'game.ReplicatedStorage.SomeModule'})))
finally:
    mcp.close()
'@ | py -
```

Tool argument shapes that have been observed to matter:

| Tool | Arguments |
| --- | --- |
| `script_read` | `{"target_file":"game.ReplicatedStorage.ModuleName"}` |
| `multi_edit` | `{"datamodel_type":"Edit","file_path":"game.ServerScriptService.ScriptName","edits":[{"old_string":"...","new_string":"..."}]}` |
| `execute_luau` | `{"datamodel_type":"Edit"|"Server"|"Client","code":"..."}` |
| `start_stop_play` | `{"is_start":true}` or `{"is_start":false}` |
| `script_search` | `{"keywords":"Quest"}` |
| `script_grep` | `{"query":"inicioQuestAtiva"}` |
| `inspect_instance` | `{"path":"ReplicatedStorage.DialogoConfig"}` |

### 5. What happened in the successful recovery case

Observed sequence:

1. Native Roblox MCP tools were not exposed to Codex, so direct tool calls were impossible.
2. `%LOCALAPPDATA%\Roblox\mcp.bat` existed, confirming the local bridge launcher was installed.
3. `list_roblox_studios` initially returned `{"studios":[]}`, meaning the proxy was reachable but had no active Studio target.
4. Starting `cmd.exe /c %LOCALAPPDATA%\Roblox\mcp.bat` launched the bridge process.
5. After Studio MCP was enabled in Roblox Studio, `list_roblox_studios` returned the open place, for example `Universo de Anime`.
6. Because native MCP tools still were not exposed in Codex, all Roblox operations went through `roblox_mcp_probe.py`.
7. The helper then allowed `script_read`, `multi_edit`, `start_stop_play`, `user_mouse_input`, `execute_luau`, `screen_capture`, and `get_console_output`.

## Diagnosing State

If `initialize` and `tools/list` work but game tools say no active Studio:

- `list_roblox_studios` may return `{"studios":[]}`.
- Other calls may say: `Unable to find an active Studio instance...`.
- Ask the user to open Roblox Studio, open a place, and enable the MCP server in Assistant Settings.
- Retry after Studio is connected. Do not edit config blindly.

If multiple studios are connected:

- Read `list_roblox_studios`.
- Use `set_active_studio` only after choosing the correct `studio_id`. Before modifications, confirm if ambiguous.

If `Port already in use` appears on stderr:

- This can be normal. A previous StudioMCP host may be running; the new client can connect as a proxy.

## Exploration Pattern

Start broad, then narrow:

1. `list_roblox_studios`
2. `search_game_tree` with `head_limit` and `max_depth`
3. Search main containers:
   - `Workspace`
   - `ReplicatedStorage`
   - `ServerScriptService`
   - `ServerStorage`
   - `StarterPlayer`
   - `StarterGui`
   - `StarterPack`
4. Find scripts:
   - `search_game_tree` with `instance_type: "BaseScript"`
   - `script_search` for script-name fragments
   - `script_grep` for contents
5. Read scripts with `script_read`.
6. Inspect objects with `inspect_instance`.

Use `head_limit` and `max_depth` aggressively. Full trees are noisy and can waste context.

## Read-Only First

Observed read-only tools include:

- `list_roblox_studios`
- `search_game_tree`
- `script_search`
- `script_grep`
- `script_read`
- `inspect_instance`
- `get_console_output`
- `screen_capture`
- `http_get`

Use only read-only tools unless the user explicitly asks for changes.

## Editing Safely

Before editing:

1. Read the full target script with `script_read`.
2. Identify exact text to replace.
3. Use dot paths such as `game.ServerScriptService.MyScript`.
4. Use `multi_edit` for script changes.
5. Match `old_string` exactly, including tabs/spaces.
6. If `multi_edit` fails, re-read the script and copy the current exact text.

`multi_edit` is the preferred way to change script source. Avoid using `execute_luau` to assign `ModuleScript.Source` or `Script.Source` as the primary edit path; in practice it can appear to run and print success while the source does not persist in StudioMCP.

When editing text with accents or other non-ASCII characters:

- Set `$env:PYTHONIOENCODING='utf-8'` before inline Python.
- Prefer `old_string` anchors around stable ASCII lines when possible.
- If `old_string` still fails, narrow the edit and re-read with `script_read`.
- Be aware that tool errors or PowerShell output may display mojibake such as `Voc?` even when the source contains `Você`.

`script_read` output is formatted for display with line numbers. Do not feed numbered lines back into `multi_edit`. Use it to identify exact source, then copy only the code after the line marker. `inspect_instance` can expose a `properties.Source` field for raw source inspection, but long scripts may be truncated.

For missing `RemoteEvent`s, prefer creating them from server scripts at runtime or placing them intentionally in `ReplicatedStorage` only when the user asked for structural edits.

Avoid `execute_luau` unless necessary; it is marked destructive/open-world. If used for diagnostics, make the code read-only and explain why.

## Verification Pattern

After modifications:

1. Re-read changed scripts with `script_read`.
2. Capture `get_console_output` before play.
3. Use `start_stop_play` only if runtime verification is needed.
4. Inspect runtime objects, such as `ReplicatedStorage.SomeRemote`.
5. Capture `get_console_output` after a short wait.
6. Stop play mode.
7. Report exact changed scripts and verification evidence.

Runtime-created objects may exist only while the game is playing. Inspect them during Play before stopping.

For ModuleScript config checks, prefer a fresh Play session for runtime verification. `require()` can return cached values in Edit context after source edits. Stop Play, start Play, wait for server scripts to load, run `execute_luau` with `datamodel_type: "Server"`, print a unique marker such as `GREEN_OK: ...`, then read `get_console_output`.

`execute_luau` often returns `nil` even when the code printed useful diagnostics. Treat `get_console_output` as the evidence source, and filter for unique markers because Studio/plugin/asset warnings can be noisy and unrelated.

## Common Problems

| Symptom | Meaning | Fix |
| --- | --- | --- |
| `OSError: [Errno 22] Invalid argument` after `Content-Length` writes | Wrong framing for this proxy | Use newline-delimited JSON-RPC |
| `studios: []` | Proxy is alive, but no Studio/place is connected | Ask user to open Studio/place and enable MCP |
| `Unable to find an active Studio instance` | No active target for game tools | Run `list_roblox_studios`; set/confirm active Studio |
| `old_string` not found in `multi_edit` | Whitespace or stale source mismatch | Re-read with `script_read`, then retry exact text |
| `execute_luau` prints success but script source is unchanged | `Source` assignment did not persist through StudioMCP | Use `multi_edit` against the script instead |
| Runtime `require()` sees old ModuleScript values | ModuleScript cache or stale Play session | Restart Play Mode and verify on `Server` |
| Console is full of asset/plugin warnings | Studio noise unrelated to the edit | Print unique markers and filter console output |
| Tools list is huge | Raw `tools/list` is verbose | Summarize names/annotations; do not paste full schemas |
| Runtime object missing before Play | Created by server script only during runtime | Start Play, wait briefly, inspect before Stop |



