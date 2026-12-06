@echo off
setlocal
title UIManGo MCP - installer
set "UIM_BAT=%~f0"
set "UIM_ARG=%~1"

powershell -NoProfile -ExecutionPolicy Bypass -Command "$s = Get-Content -Raw -LiteralPath $env:UIM_BAT; $i = $s.LastIndexOf('#PS' + 'START'); if ($i -lt 0) { Write-Host 'corrupt file' -ForegroundColor Red; exit 1 }; Invoke-Expression $s.Substring($i + 8)"
set "RC=%ERRORLEVEL%"
echo.
pause
exit /b %RC%

#PSSTART
$ErrorActionPreference = 'Stop'
$Host.UI.RawUI.WindowTitle = 'UIManGo MCP - installer'

$root = Split-Path -Parent $env:UIM_BAT
$exe  = Join-Path $root 'bin\uimango-mcp.exe'
if (-not (Test-Path $exe)) { $exe = Join-Path $root 'target\release\uimango-mcp.exe' }
$listOnly = ($env:UIM_ARG -match 'list')

function Line($t) { Write-Host $t }
function Head($t) {
    Write-Host ''
    Write-Host ('=' * 62) -ForegroundColor DarkCyan
    Write-Host "  $t" -ForegroundColor Cyan
    Write-Host ('=' * 62) -ForegroundColor DarkCyan
}

Head 'UIManGo MCP installer'
Line "Binary : $exe"

if (-not (Test-Path $exe)) {
    Write-Host ''
    Write-Host '[X] Binary not found.' -ForegroundColor Red
    Line '    expected: bin\uimango-mcp.exe next to this file'
    exit 1
}
Write-Host '        OK' -ForegroundColor Green

# ---------------------------------------------------------------- targets
$targets = @(
    @{ Name = 'WorkBuddy';       Path = "$env:USERPROFILE\.workbuddy-ai\mcp.json" },
    @{ Name = 'Claude Desktop';  Path = "$env:APPDATA\Claude\claude_desktop_config.json" },
    @{ Name = 'Claude Code CLI'; Path = "$env:USERPROFILE\.claude.json" },
    @{ Name = 'Cursor';          Path = "$env:USERPROFILE\.cursor\mcp.json" },
    @{ Name = 'Windsurf';        Path = "$env:USERPROFILE\.codeium\windsurf\mcp_config.json" },
    @{ Name = 'Cline (VS Code)'; Path = "$env:APPDATA\Code\User\globalStorage\saoudrizwan.claude-dev\settings\cline_mcp_settings.json" },
    @{ Name = 'Gemini CLI';      Path = "$env:USERPROFILE\.gemini\settings.json" }
)

$found = @()
foreach ($t in $targets) {
    $exists = Test-Path $t.Path
    $dirOk  = $false
    $parent = Split-Path $t.Path -Parent
    if ($parent) { $dirOk = Test-Path $parent }
    if ($exists -or ($dirOk -and $parent -ne $env:USERPROFILE)) {
        $found += [pscustomobject]@{
            Name   = $t.Name
            Path   = $t.Path
            Exists = $exists
            Has    = $false
        }
    }
}

if ($found.Count -eq 0) {
    Write-Host ''
    Write-Host '[!] No AI CLI detected on this machine.' -ForegroundColor Yellow
    Line '    Create one of these config files manually:'
    foreach ($t in $targets) { Line ("      - " + $t.Name.PadRight(16) + " " + $t.Path) }
    exit 1
}

# da cai chua?
foreach ($f in $found) {
    if ($f.Exists) {
        try {
            $raw = Get-Content -Raw -LiteralPath $f.Path
            if ($raw -match '"uimango"') { $f.Has = $true }
        } catch { }
    }
}

Head 'Detected AI CLIs'
$i = 0
foreach ($f in $found) {
    $i++
    $mark = '   '
    $col  = 'Gray'
    if ($f.Has) { $mark = '[+]'; $col = 'Green' }
    elseif ($f.Exists) { $mark = '[ ]'; $col = 'White' }
    else { $mark = '[?]'; $col = 'DarkGray' }
    Write-Host ("  {0} {1}. {2}" -f $mark, $i, $f.Name.PadRight(18)) -ForegroundColor $col -NoNewline
    Write-Host (" {0}" -f $f.Path) -ForegroundColor DarkGray
}
Write-Host ''
Write-Host '  [+] already configured   [ ] config exists, empty   [?] folder exists, no config yet' -ForegroundColor DarkGray

if ($listOnly) { exit 0 }

Head 'Where to install'
Line '  Type one or more numbers (e.g. 1,3)  -  or  A = all  -  or  Q = quit'
$sel = Read-Host '  Choice'
if ($sel -match '^[Qq]$') { exit 0 }

$picked = @()
if ($sel -match '^[Aa]$') {
    $picked = $found
} else {
    foreach ($n in ($sel -split '[,\s]+' | Where-Object { $_ -ne '' })) {
        if ($n -match '^\d+$') {
            $idx = [int]$n - 1
            if ($idx -ge 0 -and $idx -lt $found.Count) { $picked += $found[$idx] }
        }
    }
}
if ($picked.Count -eq 0) { Write-Host '  nothing selected.' -ForegroundColor Yellow; exit 1 }

# ---------------------------------------------------------------- write
function Add-Uimango($path) {
    $dir = Split-Path $path -Parent
    if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }

    $cfg = $null
    if (Test-Path $path) {
        $bak = "$path.bak-" + (Get-Date -Format 'yyyyMMdd-HHmmss')
        Copy-Item -LiteralPath $path -Destination $bak -Force
        Write-Host "    backup -> $bak" -ForegroundColor DarkGray
        try {
            $raw = Get-Content -Raw -LiteralPath $path
            if ($raw.Trim().Length -gt 0) { $cfg = $raw | ConvertFrom-Json }
        } catch {
            Write-Host '    [!] existing file is not valid JSON - skipped' -ForegroundColor Yellow
            return $false
        }
    }
    if (-not $cfg) { $cfg = [pscustomobject]@{} }

    if (-not ($cfg.PSObject.Properties.Name -contains 'mcpServers')) {
        $cfg | Add-Member -NotePropertyName mcpServers -NotePropertyValue ([pscustomobject]@{}) -Force
    }
    $entry = [pscustomobject]@{ command = $exe; args = @() }
    $cfg.mcpServers | Add-Member -NotePropertyName uimango -NotePropertyValue $entry -Force

    $json = $cfg | ConvertTo-Json -Depth 40
    [IO.File]::WriteAllText($path, $json, (New-Object System.Text.UTF8Encoding($false)))
    return $true
}

Head 'Writing config'
$ok = 0
foreach ($f in $picked) {
    Write-Host ("  " + $f.Name) -ForegroundColor Cyan
    try {
        if (Add-Uimango $f.Path) {
            Write-Host ("    -> " + $f.Path) -ForegroundColor Green
            $ok++
        }
    } catch {
        Write-Host ("    [X] " + $_.Exception.Message) -ForegroundColor Red
    }
}

Head 'Done'
Line "  configured: $ok / $($picked.Count)"
Line ''
Line '  Next steps:'
Line '    1. Fully quit and reopen the app(s) above.'
Line '    2. Approve / trust the "uimango" server when it asks'
Line '       (WorkBuddy: + menu -> Connectors -> Custom connectors -> Trust).'
Line '    3. Ask the agent: "render samples/uimango_demo.lua at 1280x720".'
Line ''
Line '  Manual config (any other MCP client):'
Line ('    { "mcpServers": { "uimango": { "command": "' + $exe + '" } } }')
