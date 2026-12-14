# session_start.ps1 - SessionStart hook (source: startup, resume, clear, compact).
# Runs the kit start script and tells the assistant to do the session start of
# .start.md before it does anything else. After a context summary (compact) the
# harness says "resume directly"; this hook says: read the rules first, then resume.
# Prints to stdout (the harness adds it to the context) and never fails.
# Origin: a project of the kit's author, 2026-11-15: after a summary the start was skipped.

$ErrorActionPreference = 'SilentlyContinue'
$source = 'unknown'
try {
    $raw = [Console]::In.ReadToEnd()
    if ($raw) { $source = [string](($raw | ConvertFrom-Json).source) }
} catch { }
if ($source -notmatch '^[a-z]+$') { $source = 'unknown' }

$tools = Split-Path -Parent $PSScriptRoot
$root = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $tools))
Set-Location $root

# Kit check, before anything of the kit runs (also before lib.ps1): every kit file against the
# fingerprints the user approved (_session/user/kit_trust, written by trust.ps1, git-ignored: no
# pull and no pull request changes it). Silent when all match. A difference: start.ps1 is not run.
# Self-contained on purpose. Limit: a change of this hook file itself is not caught here.
function Get-HookHash([string]$path) {
    $text = [System.IO.File]::ReadAllText($path).Replace("`r`n", "`n")
    $sha = [System.Security.Cryptography.SHA256]::Create()
    return (($sha.ComputeHash((New-Object System.Text.UTF8Encoding($false)).GetBytes($text)) | ForEach-Object { $_.ToString('x2') }) -join '')
}
$kit = Split-Path -Parent $tools
$kitCheck = 'ok'
$kitChanged = @()
$manifestPath = Join-Path $kit 'manifest'
$trustPath = Join-Path $root '_session/user/kit_trust'
try {
    $approved = @{}
    if (Test-Path -LiteralPath $trustPath) {
        foreach ($l in [System.IO.File]::ReadAllLines($trustPath)) {
            if ($l -match '^file:\s*([0-9a-f]{64})\s+(.+)$') { $approved[$Matches[2].Trim()] = $Matches[1] }
        }
    }
    if ($approved.Count -eq 0) {
        $kitCheck = 'no trust'
        if (-not (Test-Path -LiteralPath $manifestPath)) { $kitCheck = 'no manifest' }
    } else {
        $present = @{}
        foreach ($f in (Get-ChildItem -LiteralPath $kit -Recurse -File)) {
            $rel = $f.FullName.Substring($kit.Length + 1).Replace('\', '/')
            $present[$rel] = $true
            if (-not $approved.ContainsKey($rel)) { $kitChanged += "$rel (new, not approved)" }
            elseif ((Get-HookHash $f.FullName) -ne $approved[$rel]) { $kitChanged += $rel }
        }
        foreach ($rel in $approved.Keys) { if (-not $present.ContainsKey($rel)) { $kitChanged += "$rel (missing)" } }
        if ($kitChanged.Count -gt 0) { $kitCheck = 'changed' }
    }
} catch { $kitCheck = 'changed'; $kitChanged += "check failed: $_" }

Write-Output "SESSION START (hook, source: $source). Do this first, before any other work, without asking:"
if ($source -eq 'compact') {
    Write-Output "A context summary was just made. Do NOT resume 'as if the break never happened'. The agreements of the kit are not in the summary."
}
Write-Output "1. Read the output of the start script below (it is already run by this hook; do not run it again)."
Write-Output "2. Read _session/kit/core.md in full, _session/user/user.md, _session/user/preferences.md, _session/this_repo/baseline.md."
if ($source -eq 'compact') {
    Write-Output "3. Ask only the gaps the report below lists. This is not a new session: no other start questions."
    Write-Output "4. Read the current task file and the last 20 journal lines, then continue that task. Say in one line that the rules were read again."
} else {
    $notTracked = $false
    if ($kitCheck -ne 'changed') {
        try {
            . (Join-Path $tools 'lib.ps1')
            $notTracked = Test-TimeNotTracked (Join-Path $root '_session\this_repo\baseline.md')
        } catch { }
    }
    if ($notTracked) {
        Write-Output "3. Follow core.md 'Session Start'. Time is not tracked here (baseline.md): no gap questions, no question about work done without the assistant."
    } else {
        Write-Output "3. Follow core.md 'Session Start': ask open gaps with the question tool, ask for work done without the assistant."
    }
    Write-Output "4. Then continue the task named below. Say in one line that the start was done."
}
if ($kitCheck -eq 'changed') {
    Write-Output "----- KIT CHECK: CHANGED -----"
    Write-Output "Kit files differ from the kit the user approved (_session/user/kit_trust):"
    foreach ($c in $kitChanged) { Write-Output "  $c" }
    Write-Output "start.ps1 was NOT run. Tell the user this first. Run no kit script until the user has looked at the change and decided. A change the user wants is approved with trust.ps1."
    exit 0
}
if ($kitCheck -eq 'no trust') {
    Write-Output "KIT CHECK: no approved kit on this machine (_session/user/kit_trust), the kit scripts are not verified. Tell the user. Once, after the user has checked the kit, with the user's word: pwsh -NoProfile -File _session/kit/tools/trust.ps1"
}
if ($kitCheck -eq 'no manifest') {
    Write-Output "KIT CHECK: no _session/kit/manifest, the kit scripts cannot be verified. Tell the user."
}
Write-Output "----- start.ps1 -----"
try {
    $shell = (Get-Process -Id $PID).Path
    & $shell -NoProfile -File (Join-Path $tools 'start.ps1') -Source $source 2>&1 | ForEach-Object { Write-Output $_ }
} catch { Write-Output "start.ps1 could not run: $_" }
exit 0
