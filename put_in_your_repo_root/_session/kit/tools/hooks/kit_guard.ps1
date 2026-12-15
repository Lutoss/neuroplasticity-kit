# kit_guard.ps1 - runs a kit hook only while the kit is the one the user approved.
# Installed once per machine OUTSIDE every repository (install_guard.ps1 copies it to
# ~/.claude/neuroplasticity/), and called from the user's own harness settings, never from a
# file in a repository: a pull or a pull request can change neither this copy nor those settings.
#
#   kit_guard.ps1 <session_start | journal_stamp | topic_reminder> [arguments of the hook]
#
# In a folder without the kit it does nothing. Otherwise it compares every kit file with the
# fingerprints in _session/user/kit_trust (written by trust.ps1). All match: the repository's hook
# runs, with the same input. A difference: no hook runs; session start reports it. No approval yet:
# the hook runs as before (it says itself that the kit is not verified). Never fails, never blocks.

param(
    [Parameter(Position = 0)][string]$Hook = '',
    [Parameter(Position = 1, ValueFromRemainingArguments = $true)][string[]]$HookArgs = @()
)

$ErrorActionPreference = 'SilentlyContinue'
if ($Hook -notin 'session_start', 'journal_stamp', 'topic_reminder') { exit 0 }
$root = $env:CLAUDE_PROJECT_DIR
if (-not $root) { $root = (Get-Location).Path }
$kit = Join-Path $root '_session/kit'
$script = Join-Path $kit "tools/hooks/$Hook.ps1"
if (-not (Test-Path -LiteralPath $script)) { exit 0 }   # not a repository with the kit

$raw = ''
try { $raw = [Console]::In.ReadToEnd() } catch { }

function Get-GuardHash([string]$path) {
    $text = [System.IO.File]::ReadAllText($path).Replace("`r`n", "`n")
    $sha = [System.Security.Cryptography.SHA256]::Create()
    return (($sha.ComputeHash((New-Object System.Text.UTF8Encoding($false)).GetBytes($text)) | ForEach-Object { $_.ToString('x2') }) -join '')
}

$approved = @{}
$trustPath = Join-Path $root '_session/user/kit_trust'
if (Test-Path -LiteralPath $trustPath) {
    foreach ($l in [System.IO.File]::ReadAllLines($trustPath)) {
        if ($l -match '^file:\s*([0-9a-f]{64})\s+(.+)$') { $approved[$Matches[2].Trim()] = $Matches[1] }
    }
}
$changed = @()
if ($approved.Count -gt 0) {
    try {
        $present = @{}
        foreach ($f in (Get-ChildItem -LiteralPath $kit -Recurse -File)) {
            $rel = $f.FullName.Substring($kit.Length + 1).Replace('\', '/')
            $present[$rel] = $true
            if (-not $approved.ContainsKey($rel)) { $changed += "$rel (new, not approved)" }
            elseif ((Get-GuardHash $f.FullName) -ne $approved[$rel]) { $changed += $rel }
        }
        foreach ($rel in $approved.Keys) { if (-not $present.ContainsKey($rel)) { $changed += "$rel (missing)" } }
    } catch { $changed += "check failed: $_" }
}

if ($changed.Count -gt 0) {
    if ($Hook -eq 'session_start') {
        Write-Output "SESSION START (kit guard). ----- KIT CHECK: CHANGED -----"
        Write-Output "Kit files differ from the kit the user approved (_session/user/kit_trust):"
        foreach ($c in $changed) { Write-Output "  $c" }
        Write-Output "No kit hook and no kit script was run. Tell the user this first. Run no kit script until the user has looked at the change and decided. A change the user wants is approved with trust.ps1."
    } elseif ($Hook -eq 'topic_reminder') {
        Write-Output "KIT CHECK (kit guard): kit files changed since the user approved them; the kit hooks are paused. Tell the user."
    }
    exit 0
}

try {
    $shell = (Get-Process -Id $PID).Path
    $raw | & $shell -NoProfile -File $script @HookArgs 2>&1 | ForEach-Object { Write-Output $_ }
} catch { }
exit 0
