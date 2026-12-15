# check.ps1 - checks what a script can check. Read-only: it changes nothing.
# Exit code 0 = no errors, 1 = errors.

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib.ps1')
$p = Get-SessionPaths
$errors = New-Object System.Collections.Generic.List[string]
$warnings = New-Object System.Collections.Generic.List[string]

function Get-Relative([string]$path) { return $path.Substring($p.Repo.Length + 1).Replace('\', '/') }
# The legacy folder holds the files of the old layout unchanged (names and width): not checked.
# Compared with "/" so it holds on Windows and macOS alike.
function Test-InLegacy([string]$path) { return ($path.Replace('\', '/') -like '*/_session/this_repo/legacy/*') }

Write-Output ("Checking: {0}" -f $p.Repo)

# 1. Required files and folders
# README.md is not brought by the kit; the project survey creates it from templates/readme.md.
if (-not (Test-Path -LiteralPath (Join-Path $p.Repo 'README.md'))) { $warnings.Add('no README.md yet (the project survey creates it from _session/kit/templates/readme.md)') }
foreach ($rel in '.start.md', '_session\kit\core.md', '_session\kit\version', '_session\this_repo\baseline.md', '_session\this_repo\current_task', '_session\this_repo\tasks\open', '_session\this_repo\tasks\closed', '_session\this_repo\journal') {
    if (-not (Test-Path -LiteralPath (Join-Path $p.Repo $rel))) { $errors.Add("missing: $($rel.Replace('\', '/'))") }
}

# 2. Names inside _session: lower case a-z, digits, - _ .
foreach ($item in (Get-ChildItem -LiteralPath $p.Session -Recurse -Force)) {
    if (Test-InLegacy $item.FullName) { continue }
    if ($item.Name -cnotmatch '^[a-z0-9._-]+$') { $errors.Add("name not lower-case ASCII: $(Get-Relative $item.FullName)") }
}

# 3. Line width (README.md and markdown in _session; tables exempt)
$limit = 100
$migratedLong = 0
$migratedFiles = 0
foreach ($line in (Read-TextLines (Join-Path $p.User 'preferences.md'))) {
    if ($line -match '^- line_width_limit:\s*(\d+)') { $limit = [int]$Matches[1] }
}
$mdFiles = @(Get-ChildItem -LiteralPath $p.Session -Recurse -File -Filter '*.md')
$readme = Join-Path $p.Repo 'README.md'
if (Test-Path -LiteralPath $readme) { $mdFiles += Get-Item -LiteralPath $readme }
foreach ($file in $mdFiles) {
    if ($file.Name -in 'tasklist.md', 'timetable.md') { continue }
    # The journal is append-only: a long line there could never be fixed, so it is not checked.
    if ($file.DirectoryName -eq $p.Journal -and $file.Name -match '^\d{8}_[a-z0-9-]+\.md$') { continue }
    if (Test-InLegacy $file.FullName) { continue }
    $fileLines = Read-TextLines $file.FullName
    # Files migrated word for word keep their old line width: counted, not an error.
    $migrated = @($fileLines | Select-Object -First 6 | Where-Object { $_ -match '^Migrated ' }).Count -gt 0
    $long = 0
    $n = 0
    foreach ($line in $fileLines) {
        $n++
        if ($line.StartsWith('|')) { continue }
        if ($line.Length -gt $limit) {
            if ($migrated) { $long++ }
            else { $errors.Add(("line over {0} characters: {1}:{2} ({3})" -f $limit, (Get-Relative $file.FullName), $n, $line.Length)) }
        }
    }
    if ($long -gt 0) { $migratedLong += $long; $migratedFiles++ }
}
if ($migratedFiles -gt 0) { $warnings.Add("$migratedLong line(s) over $limit characters in $migratedFiles migrated file(s), kept word for word") }

# 4. Tasks: one file per task, the heading carries the number of the file name, no number twice
$tasks = @(Get-TaskFiles)
foreach ($t in $tasks) {
    if ($t.Head -notmatch ('^# ' + $t.Id + ':')) { $errors.Add("$($t.Id) ($($t.State)): first line is not '# $($t.Id): title'") }
}
foreach ($group in ($tasks | Group-Object Id | Where-Object { $_.Count -gt 1 })) {
    $errors.Add("task number twice (open and closed, or after a pull): $($group.Name). Use renumber.ps1")
}
foreach ($dir in $p.Open, $p.Closed) {
    if (-not (Test-Path -LiteralPath $dir)) { continue }
    foreach ($file in (Get-ChildItem -LiteralPath $dir -File)) {
        if ($file.Name -notmatch '^t\d{3,}\.md$' -and $file.Name -ne 'readme.md') { $errors.Add("not a task file name: $(Get-Relative $file.FullName)") }
    }
}
$current = Get-CurrentTask
if ($current -ne 'T000' -and @($tasks | Where-Object { $_.Id -eq $current -and $_.State -eq 'open' }).Count -eq 0) {
    $warnings.Add("current_task is $current, which is not an open task")
}

# 5. Journal: every entry line has timecode and task number; a file never runs backwards
if (Test-Path -LiteralPath $p.Journal) {
    foreach ($file in (Get-ChildItem -LiteralPath $p.Journal -File)) {
        if ($file.Name -eq 'readme.md') { continue }
        if ($file.Name -notmatch '^\d{8}_[a-z0-9-]+\.md$') { $errors.Add("not a journal file name: $(Get-Relative $file.FullName)"); continue }
        $last = ''
        $n = 0
        foreach ($line in (Read-TextLines $file.FullName)) {
            $n++
            if (-not $line.StartsWith('- ')) { continue }
            if ($line -match '^- (\d{8}_\d{6}) T\d{3,} \S') {
                if (-not (Test-Timecode $Matches[1])) { $errors.Add("journal timecode is not a real date and time: $($file.Name):$n ($($Matches[1])); start.ps1 and times.ps1 skip it"); continue }
                # A line earlier than the one before: a "correction:" line may be (it carries the real
                # clock); any other is a warning, since the append-only journal cannot be fixed.
                $code = $Matches[1]
                $text = $line -replace '^- \d{8}_\d{6} T\d{3,} ', ''
                if ($last -and ($code -lt $last)) {
                    if ($text -notmatch '^(?i)correction:') { $warnings.Add("journal runs backwards: $($file.Name):$n (a past moment goes into the text, core.md Formats)") }
                } else { $last = $code }
            } else {
                $errors.Add("journal line without '- timecode Tnnn text': $($file.Name):$n")
            }
        }
    }
}
$known = @{ 'T000' = $true }
foreach ($t in $tasks) { $known[$t.Id] = $true }
$unknown = @(Read-Journal | Where-Object { -not $known.ContainsKey($_.Task) } | ForEach-Object { $_.Task } | Sort-Object -Unique)
foreach ($id in $unknown) { $warnings.Add("journal names $id, but there is no such task file") }

# 6. Placeholders and personal files
$baseline = Read-TextLines (Join-Path $p.This 'baseline.md')
# The survey task is found by its title, not by a number: in a migrated repository T001 is an
# old task, and the survey is a step of the migration task.
$surveyOpen = @($tasks | Where-Object { $_.State -eq 'open' -and $_.Title -match '(?i)set up the project|survey|migrat' }).Count -gt 0
if (@($baseline | Where-Object { $_ -match 'FILL IN' }).Count -gt 0) {
    if ($surveyOpen) { $warnings.Add('baseline.md holds FILL IN (the project survey is open)') } else { $errors.Add('baseline.md holds FILL IN, and no open task runs the project survey (surveys/project_survey.md)') }
}
if (-not (Test-Path -LiteralPath (Join-Path $p.User 'user.md'))) { $warnings.Add('no _session/user/user.md on this machine (user survey, or carry the folder over)') }

# 7. Private places are ignored by git and nothing is tracked there. Git itself is asked: one
#    sample path per line of the kit block (the comment of the block proves nothing), then the
#    files that are there and not ignored, then the files already tracked.
if (Test-Path -LiteralPath (Join-Path $p.Repo '.git')) {
    $private = @(
        @{ Show = '_session/user/'; Sample = '_session/user/check-sample.txt'; Spec = ':(glob)_session/user/**'; Personal = $true },
        @{ Show = '_external/'; Sample = '_external/check-sample.txt'; Spec = ':(glob)_external/**'; Personal = $false },
        @{ Show = '_session/this_repo/releases/'; Sample = '_session/this_repo/releases/check-sample.txt'; Spec = ':(glob)_session/this_repo/releases/**'; Personal = $false },
        @{ Show = '_session/this_repo/transfer/*.zip'; Sample = '_session/this_repo/transfer/check-sample.zip'; Spec = ':(glob)_session/this_repo/transfer/*.zip'; Personal = $false },
        @{ Show = '_session/this_repo/deleted/'; Sample = '_session/this_repo/deleted/check-sample.txt'; Spec = ':(glob)_session/this_repo/deleted/**'; Personal = $false }
    )
    # Project survey question 6, "Track everything, no kit block": originals are committed by
    # choice, so for them it is a warning. The personal folder stays an error.
    $trackAll = Test-SettingIs (Get-BaselineSetting (Join-Path $p.This 'baseline.md') 'gitignore') 'Track everything'
    $gitFailed = $false
    $savedPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    foreach ($place in $private) {
        $found = @()
        try {
            & git -C $p.Repo check-ignore -q --no-index -- $place.Sample 2>$null
            if ($LASTEXITCODE -eq 1) { $found += ('not ignored by git, would be committed: {0}' -f $place.Show) }
            elseif ($LASTEXITCODE -ne 0) { $gitFailed = $true }
            else {
                $loose = @(& git -C $p.Repo ls-files --others --exclude-standard -- $place.Spec 2>$null)
                if ($LASTEXITCODE -ne 0) { $gitFailed = $true }
                elseif ($loose.Count -gt 0) { $found += ('not ignored by git, would be committed: {0}' -f ($loose -join ', ')) }
            }
            # Tracked files are looked up regardless of case: on Windows "_External/" is the same folder.
            $tracked = @(& git -C $p.Repo ls-files -- ($place.Spec -replace '^:\(glob\)', ':(icase,glob)') 2>$null)
            if ($LASTEXITCODE -ne 0) { $gitFailed = $true }
            elseif ($tracked.Count -gt 0) { $found += ('tracked by git although private: {0}. Untrack with "git rm --cached <path>" (keeps the file; with the user''s word)' -f ($tracked -join ', ')) }
        } catch { $gitFailed = $true }
        foreach ($f in $found) {
            if ($trackAll -and -not $place.Personal) { $warnings.Add("$f (baseline.md: gitignore track everything)") }
            elseif ($f -match 'git rm --cached') { $errors.Add($f) }
            else { $errors.Add("$f. The kit block of .gitignore protects it (rules/git.md)") }
        }
    }
    $ErrorActionPreference = $savedPreference
    if ($gitFailed) { $warnings.Add('git could not be asked whether the private folders are ignored (is git installed?)') }
}

# 8. The transfer inbox is empty: what the user dropped there is filed next to the work
#    (rules/capture.md). Older kit versions kept originals in _external/<sub>/: they show here too.
$inbox = Join-Path $p.Repo '_external'
if (Test-Path -LiteralPath $inbox) {
    $waiting = @(Get-ChildItem -LiteralPath $inbox -Recurse -File -Force)
    if ($waiting.Count -gt 0) { $warnings.Add(("transfer inbox not empty: {0} file(s) in _external/; file them next to the work (rules/capture.md)" -f $waiting.Count)) }
}

# 9. Kit files against the manifest (was the kit edited in this repository?)
#    The manifest hashes with CRLF made LF; the licence must stay byte for byte, so its line ends
#    are checked on their own (a kit copy through git on Windows can turn LF into CRLF). What
#    counts is how git stores it; a CRLF working copy of an LF file is no fault. Untracked: the file.
$licence = Join-Path $p.Kit 'license'
if (Test-Path -LiteralPath $licence) {
    $stored = ''
    if (Test-Path -LiteralPath (Join-Path $p.Repo '.git')) {
        $savedPreference = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try { $stored = [string](& git -C $p.Repo ls-files --eol -- '_session/kit/license' 2>$null) } catch { }
        $ErrorActionPreference = $savedPreference
    }
    $bad = $false
    if ($stored -match '\bi/(\S+)') { $bad = $Matches[1] -ne 'lf' }
    else { $bad = [System.IO.File]::ReadAllBytes($licence) -contains 13 }
    if ($bad) { $errors.Add('kit licence _session/kit/license has CRLF line ends: it must stay byte for byte as published (procedures/update_kit.md, step 6)') }
}
$manifest = Join-Path $p.Kit 'manifest'
if (Test-Path -LiteralPath $manifest) {
    $listed = @{}
    foreach ($line in (Read-TextLines $manifest)) {
        if ($line -match '^([0-9a-f]{64})  (.+)$') { $listed[$Matches[2]] = $Matches[1] }
    }
    foreach ($rel in $listed.Keys) {
        $file = Join-Path $p.Kit $rel.Replace('/', '\')
        if (-not (Test-Path -LiteralPath $file)) { $errors.Add("kit file missing: $rel") }
        elseif ((Get-NormalizedHash $file) -ne $listed[$rel]) { $errors.Add("kit file differs from the manifest (edited here?): $rel") }
    }
    foreach ($file in (Get-ChildItem -LiteralPath $p.Kit -Recurse -File)) {
        $rel = $file.FullName.Substring($p.Kit.Length + 1).Replace('\', '/')
        if ($rel -ne 'manifest' -and -not $listed.ContainsKey($rel)) { $errors.Add("file in kit folder that is not in the manifest: $rel") }
    }
} else {
    $warnings.Add('no _session/kit/manifest: kit files cannot be verified (run manifest.ps1 in the kit master)')
}

# 10. Source documents have their transcription "name.md" next to them (rules/capture.md).
#     Exempt: a PDF made from an .html of the same name, git-ignored files, _session/kit/, and the
#     paths in _session/this_repo/transcription_exempt.md ("- path", a folder ends with "/").
$sourceExt = @('.pdf', '.csv', '.pos', '.xlsx', '.xls', '.gbrjob', '.stl', '.step', '.stp', '.docx', '.pptx')
$exempt = @()
foreach ($line in (Read-TextLines (Join-Path $p.This 'transcription_exempt.md'))) {
    if ($line -match '^- `?([^`]+?)`?\s*$') { $exempt += $Matches[1].Trim().Replace('\', '/') }
}
$candidates = @()
$gitAsked = $false
if (Test-Path -LiteralPath (Join-Path $p.Repo '.git')) {
    $savedPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $listedFiles = @(& git -C $p.Repo ls-files --cached --others --exclude-standard 2>$null)
        if ($LASTEXITCODE -eq 0) { $candidates = $listedFiles; $gitAsked = $true }
    } catch { }
    $ErrorActionPreference = $savedPreference
}
if (-not $gitAsked) {
    $candidates = @(Get-ChildItem -LiteralPath $p.Repo -Recurse -File -Force | Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' } | ForEach-Object { Get-Relative $_.FullName })
}
$untranscribed = @()
foreach ($rel in $candidates) {
    $rel = $rel.Replace('\', '/')
    $ext = [System.IO.Path]::GetExtension($rel).ToLowerInvariant()
    if ($sourceExt -notcontains $ext) { continue }
    if ($rel.StartsWith('_session/kit/') -or $rel.StartsWith('_external/')) { continue }
    if (@($exempt | Where-Object { $rel -eq $_ -or ($_.EndsWith('/') -and $rel.StartsWith($_)) }).Count -gt 0) { continue }
    $base = $rel.Substring(0, $rel.Length - $ext.Length)
    if (Test-Path -LiteralPath (Join-Path $p.Repo ($base + '.md'))) { continue }
    if ($ext -eq '.pdf' -and (Test-Path -LiteralPath (Join-Path $p.Repo ($base + '.html')))) { continue }
    $untranscribed += $rel
}
foreach ($rel in ($untranscribed | Select-Object -First 20)) { $warnings.Add("no transcription ($([System.IO.Path]::GetFileNameWithoutExtension($rel)).md) for: $rel") }
if ($untranscribed.Count -gt 20) { $warnings.Add(("no transcription: and {0} more" -f ($untranscribed.Count - 20))) }

# 11. Hooks in a tracked settings file run without the kit guard, and a pull or a pull request can
#     change them: they belong in the user's own settings (tools/hooks/readme.md).
foreach ($rel in '.claude/settings.json', '.claude/settings.local.json') {
    $file = Join-Path $p.Repo $rel
    if (-not (Test-Path -LiteralPath $file)) { continue }
    $isTracked = $false
    if (Test-Path -LiteralPath (Join-Path $p.Repo '.git')) {
        $savedPreference = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try { $isTracked = @(& git -C $p.Repo ls-files -- $rel 2>$null).Count -gt 0 } catch { }
        $ErrorActionPreference = $savedPreference
    }
    if (-not $isTracked) { continue }
    $text = (Read-TextLines $file) -join "`n"
    if ($text -match '"hooks"\s*:') { $warnings.Add("$rel is tracked and holds hooks: they run without the kit guard and a pull request can change them; move them to the user settings (tools/hooks/readme.md)") }
    if ($text -match '[A-Za-z]:[\\/]|/Users/|/home/') { $warnings.Add("$rel is tracked and holds an absolute path: it fails on other machines") }
}

$version = Read-TextLines (Join-Path $p.Kit 'version')
if ($version.Count -gt 0) { Write-Output ("Kit version: {0}" -f $version[0].Trim()) }
Write-Output ("Tasks: {0} open, {1} closed." -f @($tasks | Where-Object { $_.State -eq 'open' }).Count, @($tasks | Where-Object { $_.State -eq 'closed' }).Count)
foreach ($w in $warnings) { Write-Output "WARN  $w" }
foreach ($e in $errors) { Write-Output "ERROR $e" }
if ($errors.Count -eq 0) { Write-Output 'RESULT: OK'; exit 0 }
Write-Output ("RESULT: {0} error(s)" -f $errors.Count)
exit 1
