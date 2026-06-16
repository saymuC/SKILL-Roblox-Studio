$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$fixtureHome = Join-Path ([System.IO.Path]::GetTempPath()) ("roblox-studio-mcp-install-test-" + [System.Guid]::NewGuid().ToString("N"))

$oldUserProfile = $env:USERPROFILE
$oldHome = $env:HOME
$oldCodexHome = $env:CODEX_HOME

try {
    New-Item -ItemType Directory -Force -Path $fixtureHome | Out-Null
    $env:USERPROFILE = $fixtureHome
    $env:HOME = $fixtureHome
    $env:CODEX_HOME = Join-Path $fixtureHome "custom-codex-home"

    $sourceDir = Join-Path $repoRoot "skills\roblox-studio-mcp"
    $installer = Join-Path $repoRoot "install.ps1"

    & $installer -SourceDir $sourceDir

    $expectedSkillFiles = @(
        (Join-Path $env:CODEX_HOME "skills\roblox-studio-mcp\SKILL.md"),
        (Join-Path $fixtureHome ".agents\skills\roblox-studio-mcp\SKILL.md"),
        (Join-Path $fixtureHome ".claude\skills\roblox-studio-mcp\SKILL.md"),
        (Join-Path $fixtureHome ".config\opencode\skills\roblox-studio-mcp\SKILL.md"),
        (Join-Path $fixtureHome ".cursor\skills\roblox-studio-mcp\SKILL.md")
    )

    foreach ($path in $expectedSkillFiles) {
        if (-not (Test-Path -LiteralPath $path)) {
            throw "Expected installed skill file missing: $path"
        }
    }

    $pycFiles = Get-ChildItem -LiteralPath $fixtureHome -Recurse -Force -Filter "*.pyc" -ErrorAction SilentlyContinue
    if ($pycFiles) {
        throw "Installer copied Python bytecode files: $($pycFiles.FullName -join ', ')"
    }

    Write-Host "install smoke passed"
}
finally {
    $env:USERPROFILE = $oldUserProfile
    $env:HOME = $oldHome
    $env:CODEX_HOME = $oldCodexHome

    if (Test-Path -LiteralPath $fixtureHome) {
        Remove-Item -LiteralPath $fixtureHome -Recurse -Force
    }
}
