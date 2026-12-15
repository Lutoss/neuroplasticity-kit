# trust.ps1 - records that the user approved the kit as it is now on this machine.
# Writes _session/user/kit_trust (git-ignored): the kit version, the fingerprint (SHA-256) of
# _session/kit/manifest, and the fingerprint of every kit file. The session start hook runs the
# kit's scripts only while every kit file still matches it; the user is not asked at each start.
# Run with the user's word: once after installing the kit, after a kit update, and in the same
# turn as a kit change the user asked for in the chat (core.md). Local changes are approved too
# and named; check.ps1 still reports them against the manifest, so the kit can learn from them.
#
#   trust.ps1 [-Expect <fingerprint>]
# -Expect: the fingerprint of the table "Kit Versions" in the kit's public README. Approves only
# when the manifest has it and every kit file matches the manifest; else nothing is written.

param([string]$Expect = '')

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib.ps1')
$p = Get-SessionPaths

$manifest = Join-Path $p.Kit 'manifest'
$official = @{}
if (Test-Path -LiteralPath $manifest) {
    foreach ($line in (Read-TextLines $manifest)) {
        if ($line -match '^([0-9a-f]{64})\s+(.+)$') { $official[$Matches[2].Trim()] = $Matches[1] }
    }
}

# Every kit file, the manifest included, with its fingerprint.
$files = @()
$local = @()
foreach ($f in (Get-ChildItem -LiteralPath $p.Kit -Recurse -File | Sort-Object FullName)) {
    $rel = $f.FullName.Substring($p.Kit.Length + 1).Replace('\', '/')
    $hash = Get-NormalizedHash $f.FullName
    $files += ('file: {0}  {1}' -f $hash, $rel)
    if ($rel -eq 'manifest') { continue }
    if (-not $official.ContainsKey($rel)) { $local += "$rel (added here)" }
    elseif ($official[$rel] -ne $hash) { $local += "$rel (changed here)" }
}
foreach ($rel in $official.Keys) {
    if (-not (Test-Path -LiteralPath (Join-Path $p.Kit $rel))) { $local += "$rel (removed here)" }
}

$version = ((Read-TextLines (Join-Path $p.Kit 'version')) -join '').Trim()
$manifestHash = ''
if (Test-Path -LiteralPath $manifest) { $manifestHash = Get-NormalizedHash $manifest }
# The published fingerprint is outside the kit (a hash inside the kit would describe itself):
# the kit's public README, table "Kit Versions", and the commit of that version.
Write-Output ("Kit version {0}, manifest SHA-256 {1}" -f $version, $manifestHash)
if ($Expect) {
    $Expect = $Expect.Trim().ToLowerInvariant()
    if ($manifestHash -ne $Expect -or $local.Count -gt 0) {
        Write-Output ("NOT approved: expected {0}" -f $Expect)
        Write-Output ("              found    {0}" -f $manifestHash)
        if ($local.Count -gt 0) { Write-Output ("              and {0} kit file(s) differ from the manifest:" -f $local.Count); foreach ($l in $local) { Write-Output "  $l" } }
        Write-Output 'Nothing written. Tell the user.'
        exit 1
    }
    Write-Output 'Matches the published fingerprint.'
} else {
    Write-Output 'At setup: compare it with the table "Kit Versions" in the README of the kit''s public repository, or run with -Expect <fingerprint>.'
}
if ($local.Count -gt 0) {
    Write-Output ("Approved with local changes against the manifest ({0}):" -f $local.Count)
    foreach ($l in $local) { Write-Output "  $l" }
} else {
    Write-Output 'All kit files match the manifest.'
}

$trustFile = Join-Path $p.User 'kit_trust'
if (-not (Test-Path -LiteralPath $p.User)) { New-Item -ItemType Directory -Force -Path $p.User | Out-Null }
$out = @(
    '# Kit the user approved on this machine. Written by _session/kit/tools/trust.ps1 with the',
    '# user''s word. Read by the session start hook. Personal, git-ignored.',
    ('version: {0}' -f $version),
    ('manifest: {0}' -f $manifestHash),
    ('approved: {0}' -f (Get-Timecode)),
    ('local changes: {0}' -f $local.Count)
) + $files
Write-TextFile $trustFile $out
Write-Output ("Approved: {0} kit files. Written: {1}" -f $files.Count, $trustFile)

# The guard outside the repository (tools/hooks/readme.md): is it there, and is it this kit's?
$guardDir = $env:KIT_GUARD_DIR
if (-not $guardDir) { $guardDir = Join-Path $HOME '.claude/neuroplasticity' }
$installed = Join-Path $guardDir 'kit_guard.ps1'
$shipped = Join-Path $p.Kit 'tools/hooks/kit_guard.ps1'
if (-not (Test-Path -LiteralPath $installed)) { Write-Output 'Kit guard: not installed on this machine (tools/hooks/readme.md, install_guard.ps1).' }
elseif ((Get-NormalizedHash $installed) -ne (Get-NormalizedHash $shipped)) { Write-Output 'Kit guard: the installed copy differs from this kit''s. With the user''s word: tools/hooks/install_guard.ps1' }
else { Write-Output 'Kit guard: installed, the same as this kit''s.' }
