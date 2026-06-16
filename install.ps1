[CmdletBinding()]
param(
    [string]$SourceDir = "",
    [string]$Repo = "",
    [string]$Ref = "main"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$SkillName = "roblox-studio-mcp"
$DefaultRepo = "SEU_USUARIO/roblox-studio-mcp-skill"

if (-not $Repo) {
    if ($env:ROBLOX_STUDIO_MCP_SKILL_REPO) {
        $Repo = $env:ROBLOX_STUDIO_MCP_SKILL_REPO
    }
    else {
        $Repo = $DefaultRepo
    }
}

function Get-HomeDirectory {
    if ($env:USERPROFILE) {
        return $env:USERPROFILE
    }
    if ($env:HOME) {
        return $env:HOME
    }

    $home = [Environment]::GetFolderPath("UserProfile")
    if ($home) {
        return $home
    }

    throw "Could not determine the user home directory."
}

function Resolve-SourceDirectory {
    param(
        [string]$RequestedSourceDir,
        [string]$Repository,
        [string]$GitRef
    )

    if ($RequestedSourceDir) {
        $resolved = [System.IO.Path]::GetFullPath($RequestedSourceDir)
        if (-not (Test-Path -LiteralPath (Join-Path $resolved "SKILL.md"))) {
            throw "SourceDir does not contain SKILL.md: $resolved"
        }
        return $resolved
    }

    if ($PSScriptRoot) {
        $localSource = Join-Path $PSScriptRoot "skills\$SkillName"
        if (Test-Path -LiteralPath (Join-Path $localSource "SKILL.md")) {
            return [System.IO.Path]::GetFullPath($localSource)
        }
    }

    if ($Repository -eq $DefaultRepo) {
        throw "Set the GitHub repo first. Replace '$DefaultRepo' in install.ps1, or set ROBLOX_STUDIO_MCP_SKILL_REPO=owner/repo before running."
    }

    $tmpRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("roblox-studio-mcp-skill-" + [System.Guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Force -Path $tmpRoot | Out-Null

    $zipPath = Join-Path $tmpRoot "repo.zip"
    $archiveUrl = "https://github.com/$Repository/archive/refs/heads/$GitRef.zip"

    try {
        Invoke-WebRequest -Uri $archiveUrl -OutFile $zipPath -UseBasicParsing
        Expand-Archive -LiteralPath $zipPath -DestinationPath $tmpRoot -Force

        $skillFile = Get-ChildItem -LiteralPath $tmpRoot -Recurse -Force -Filter "SKILL.md" |
            Where-Object { $_.FullName -like "*\skills\$SkillName\SKILL.md" } |
            Select-Object -First 1

        if (-not $skillFile) {
            throw "Could not find skills/$SkillName/SKILL.md inside $archiveUrl"
        }

        return [System.IO.Path]::GetFullPath((Split-Path -Parent $skillFile.FullName))
    }
    catch {
        throw "Failed to download skill from $archiveUrl. $($_.Exception.Message)"
    }
}

function Assert-SafeSkillTarget {
    param([string]$TargetDir)

    $fullTarget = [System.IO.Path]::GetFullPath($TargetDir)
    $parent = Split-Path -Parent $fullTarget
    $leaf = Split-Path -Leaf $fullTarget
    $parentLeaf = Split-Path -Leaf $parent

    if ($leaf -ne $SkillName -or $parentLeaf -ne "skills") {
        throw "Refusing to install to unexpected target path: $fullTarget"
    }
}

function Copy-Skill {
    param(
        [string]$Source,
        [string]$SkillsRoot
    )

    $target = Join-Path $SkillsRoot $SkillName
    Assert-SafeSkillTarget -TargetDir $target

    New-Item -ItemType Directory -Force -Path $SkillsRoot | Out-Null

    if (Test-Path -LiteralPath $target) {
        Remove-Item -LiteralPath $target -Recurse -Force
    }

    New-Item -ItemType Directory -Force -Path $target | Out-Null
    Get-ChildItem -LiteralPath $Source -Force | Copy-Item -Destination $target -Recurse -Force

    Get-ChildItem -LiteralPath $target -Recurse -Force -Directory -Filter "__pycache__" -ErrorAction SilentlyContinue |
        Remove-Item -Recurse -Force

    Get-ChildItem -LiteralPath $target -Recurse -Force -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -in @(".pyc", ".pyo") } |
        Remove-Item -Force
}

$homeDir = Get-HomeDirectory
$codexHome = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $homeDir ".codex" }
$source = Resolve-SourceDirectory -RequestedSourceDir $SourceDir -Repository $Repo -GitRef $Ref

$targets = [ordered]@{
    "Codex / Codex CLI" = Join-Path $codexHome "skills"
    "Agent-compatible" = Join-Path $homeDir ".agents\skills"
    "Claude Code CLI/Desktop" = Join-Path $homeDir ".claude\skills"
    "OpenCode" = Join-Path $homeDir ".config\opencode\skills"
    "Cursor" = Join-Path $homeDir ".cursor\skills"
}

foreach ($entry in $targets.GetEnumerator()) {
    Copy-Skill -Source $source -SkillsRoot $entry.Value
    Write-Host "Installed $SkillName for $($entry.Key): $(Join-Path $entry.Value $SkillName)"
}

Write-Host ""
Write-Host "Start a new agent session, or restart the app, if the skill is not picked up immediately."
