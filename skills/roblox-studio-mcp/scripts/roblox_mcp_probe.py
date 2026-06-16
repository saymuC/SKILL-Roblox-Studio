#!/usr/bin/env python3
"""Small line-delimited JSON-RPC client for Roblox StudioMCP.

Use when Roblox Studio MCP tools are configured locally but not exposed as
callable tools in the current Codex session.
"""

from __future__ import annotations

import argparse
import glob
import json
import os
import subprocess
import sys
import threading
import time
from queue import Empty, Queue
from typing import Any


def find_command() -> list[str]:
    localappdata = os.environ.get("LOCALAPPDATA")
    if not localappdata:
        raise SystemExit("LOCALAPPDATA is not set; this helper currently targets Windows Roblox Studio.")

    bat = os.path.join(localappdata, "Roblox", "mcp.bat")
    if os.path.exists(bat):
        return ["cmd.exe", "/c", bat]

    pattern = os.path.join(localappdata, "Roblox", "Versions", "version-*", "StudioMCP.exe")
    candidates = sorted(glob.glob(pattern), key=os.path.getmtime, reverse=True)
    if candidates:
        return [candidates[0]]

    raise SystemExit("Could not find Roblox StudioMCP. Expected %LOCALAPPDATA%\\Roblox\\mcp.bat or StudioMCP.exe.")


class RobloxMCP:
    def __init__(self, timeout: float = 20.0, verbose: bool = False) -> None:
        self.timeout = timeout
        self.verbose = verbose
        self.command = find_command()
        self.proc = subprocess.Popen(
            self.command,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=False,
        )
        self.messages: Queue[dict[str, Any]] = Queue()
        self.stderr: list[str] = []
        threading.Thread(target=self._read_stdout, daemon=True).start()
        threading.Thread(target=self._read_stderr, daemon=True).start()

    def _read_stdout(self) -> None:
        assert self.proc.stdout is not None
        for raw in iter(self.proc.stdout.readline, b""):
            line = raw.decode("utf-8", errors="replace").strip()
            if not line:
                continue
            try:
                self.messages.put(json.loads(line))
            except Exception as exc:
                self.messages.put({"_raw": line[:1000], "_parse_error": repr(exc)})

    def _read_stderr(self) -> None:
        assert self.proc.stderr is not None
        for raw in iter(self.proc.stderr.readline, b""):
            line = raw.decode("utf-8", errors="replace").rstrip()
            self.stderr.append(line)
            if self.verbose:
                print(line, file=sys.stderr)

    def send(self, obj: dict[str, Any]) -> None:
        assert self.proc.stdin is not None
        data = (json.dumps(obj, separators=(",", ":")) + "\n").encode("utf-8")
        self.proc.stdin.write(data)
        self.proc.stdin.flush()

    def wait_for_id(self, request_id: int) -> dict[str, Any] | None:
        deadline = time.time() + self.timeout
        while time.time() < deadline:
            try:
                msg = self.messages.get(timeout=0.1)
            except Empty:
                if self.proc.poll() is not None:
                    break
                continue
            if msg.get("id") == request_id:
                return msg
        return None

    def initialize(self) -> dict[str, Any] | None:
        self.send(
            {
                "jsonrpc": "2.0",
                "id": 1,
                "method": "initialize",
                "params": {
                    "protocolVersion": "2024-11-05",
                    "capabilities": {},
                    "clientInfo": {"name": "roblox-mcp-probe", "version": "0.1"},
                },
            }
        )
        init = self.wait_for_id(1)
        self.send({"jsonrpc": "2.0", "method": "notifications/initialized", "params": {}})
        return init

    def list_tools(self) -> dict[str, Any] | None:
        self.send({"jsonrpc": "2.0", "id": 2, "method": "tools/list", "params": {}})
        return self.wait_for_id(2)

    def call_tool(self, request_id: int, name: str, arguments: dict[str, Any] | None = None) -> dict[str, Any] | None:
        self.send(
            {
                "jsonrpc": "2.0",
                "id": request_id,
                "method": "tools/call",
                "params": {"name": name, "arguments": arguments or {}},
            }
        )
        return self.wait_for_id(request_id)

    def close(self) -> None:
        try:
            self.proc.terminate()
            self.proc.wait(timeout=2)
        except Exception:
            try:
                self.proc.kill()
            except Exception:
                pass


def text_content(msg: dict[str, Any] | None) -> str:
    if msg is None:
        return "<no response>"
    if "error" in msg:
        return "ERROR " + json.dumps(msg["error"], ensure_ascii=False)
    parts: list[str] = []
    for item in msg.get("result", {}).get("content", []):
        if item.get("type") == "text":
            parts.append(item.get("text", ""))
        else:
            parts.append(json.dumps(item, ensure_ascii=False))
    return "\n".join(parts)


def compact_tools(msg: dict[str, Any] | None) -> list[dict[str, Any]]:
    tools = []
    for tool in (msg or {}).get("result", {}).get("tools", []):
        annotations = tool.get("annotations") or {}
        tools.append(
            {
                "name": tool.get("name"),
                "title": annotations.get("title"),
                "readOnly": annotations.get("readOnlyHint"),
            }
        )
    return tools


def main() -> int:
    parser = argparse.ArgumentParser(description="Probe or call Roblox StudioMCP over newline-delimited JSON-RPC.")
    parser.add_argument("--probe", action="store_true", help="Run a safe read-only connectivity probe.")
    parser.add_argument("--list-tools", action="store_true", help="Print compact tools/list output.")
    parser.add_argument("--call", help="Call one MCP tool by name.")
    parser.add_argument("--args-json", default="{}", help="JSON object for --call arguments.")
    parser.add_argument("--timeout", type=float, default=20.0)
    parser.add_argument("--verbose", action="store_true")
    args = parser.parse_args()

    if not (args.probe or args.list_tools or args.call):
        args.probe = True

    client = RobloxMCP(timeout=args.timeout, verbose=args.verbose)
    try:
        init = client.initialize()
        tools = client.list_tools()
        output: dict[str, Any] = {
            "command": client.command,
            "initialize": init.get("result", {}) if init else None,
        }

        if args.list_tools or args.probe:
            output["tools"] = compact_tools(tools)

        if args.probe:
            output["studios"] = text_content(client.call_tool(3, "list_roblox_studios"))
            output["tree_sample"] = text_content(
                client.call_tool(4, "search_game_tree", {"head_limit": 20, "max_depth": 2})
            )

        if args.call:
            try:
                call_args = json.loads(args.args_json)
            except json.JSONDecodeError as exc:
                raise SystemExit(f"--args-json is not valid JSON: {exc}") from exc
            if not isinstance(call_args, dict):
                raise SystemExit("--args-json must decode to an object")
            output["call"] = client.call_tool(5, args.call, call_args)

        if client.stderr:
            output["stderr_tail"] = client.stderr[-10:]

        print(json.dumps(output, indent=2, ensure_ascii=False))
        return 0
    finally:
        client.close()


if __name__ == "__main__":
    raise SystemExit(main())
