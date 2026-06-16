# Roblox Studio MCP Skill

Skill reutilizavel para trabalhar com Roblox Studio via StudioMCP no Codex, Codex CLI, Claude Code, OpenCode e Cursor.

## Onde ficam os arquivos

No repositorio:

```text
skills/roblox-studio-mcp/SKILL.md
skills/roblox-studio-mcp/agents/anthropic.yaml
skills/roblox-studio-mcp/agents/cursor.yaml
skills/roblox-studio-mcp/agents/opencode.yaml
skills/roblox-studio-mcp/agents/openai.yaml
skills/roblox-studio-mcp/scripts/roblox_mcp_probe.py
install.ps1
install.sh
tests/install-smoke.ps1
tests/install-smoke.sh
```

Depois de instalar, o instalador copia a skill para:

| Ferramenta | Caminho |
| --- | --- |
| Codex / Codex CLI | `$CODEX_HOME/skills/roblox-studio-mcp` ou `~/.codex/skills/roblox-studio-mcp` |
| Padrao Agent Skills | `~/.agents/skills/roblox-studio-mcp` |
| Claude Code CLI/Desktop | `~/.claude/skills/roblox-studio-mcp` |
| OpenCode | `~/.config/opencode/skills/roblox-studio-mcp` |
| Cursor | `~/.cursor/skills/roblox-studio-mcp` |

## Instalar

Clone local:

```powershell
.\install.ps1
```

```bash
./install.sh
```

GitHub raw install:

Antes de publicar, troque `SEU_USUARIO/roblox-studio-mcp-skill` pelo seu `owner/repo` real.

Windows PowerShell:

```powershell
irm https://raw.githubusercontent.com/SEU_USUARIO/roblox-studio-mcp-skill/main/install.ps1 | iex
```

macOS, Linux, ou WSL:

```bash
curl -fsSL https://raw.githubusercontent.com/SEU_USUARIO/roblox-studio-mcp-skill/main/install.sh | bash
```

Reinicie o app ou abra uma nova sessao do agente se a skill nao aparecer imediatamente.

Claude.ai no navegador pode exigir upload manual de um zip pela UI. Claude Code CLI/Desktop usam `~/.claude/skills`.

## Habilitar MCP no Roblox Studio

Após a instalação da Skill, entre no Roblox Studio, vá em "Assistente" (Pode ser necessário habilitar essa opção nas configurações.)

Quando a tela abrir, vá no canto superior direito e clique nos 3 pontinhos.

Ao abrir clique em "Manage MCP Servers", habilite todas as opções disponíveis!

## Requisitos

Para instalar:

- Windows: PowerShell 5+.
- macOS/Linux/WSL: `curl` e `tar`.
- Git nao e necessario para instalar usando os comandos raw.

Para usar a skill:

- Roblox Studio instalado.
- StudioMCP habilitado no Roblox Studio.
- Python 3 quando o agente precisar usar `scripts/roblox_mcp_probe.py` como fallback. No Windows, os exemplos usam `py`; no macOS/Linux, use `python3` se `py` nao existir.

## Verificar

Rode os smoke tests de um clone local:

```powershell
.\tests\install-smoke.ps1
```

```bash
bash tests/install-smoke.sh
```

Valide o metadata da skill:

```powershell
py "$env:USERPROFILE\.codex\skills\.system\skill-creator\scripts\quick_validate.py" .\skills\roblox-studio-mcp
```

## Uso

Depois de instalar, peca ao agente para usar a skill `roblox-studio-mcp`, ou invoque diretamente em ferramentas que suportam slash commands:

```text
/roblox-studio-mcp
```

Roblox Studio precisa estar aberto com o place carregado, e o StudioMCP precisa estar habilitado.

## Fontes

- Claude Code skills: <https://code.claude.com/docs/en/slash-commands>
- OpenCode Agent Skills: <https://opencode.ai/docs/skills/>
- Cursor Agent Skills: <https://cursor.com/docs/skills>
