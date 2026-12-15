# install_guard.ps1 - copies kit_guard.ps1 out of the repository into the user's folder
# (~/.claude/neuroplasticity/, or $env:KIT_GUARD_DIR) and prints the hook block for the user's own
# harness settings (~/.claude/settings.json). It edits no settings file. Run with the user's word:
# once per machine, and when trust.ps1 says the installed guard differs from the kit's.

$ErrorActionPreference = 'Stop'
$dir = $env:KIT_GUARD_DIR
if (-not $dir) { $dir = Join-Path $HOME '.claude/neuroplasticity' }
if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
$target = Join-Path $dir 'kit_guard.ps1'
$before = ''
if (Test-Path -LiteralPath $target) { $before = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash }
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'kit_guard.ps1') -Destination $target -Force
$after = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
if (-not $before) { Write-Output "Installed: $target" }
elseif ($before -eq $after) { Write-Output "Unchanged: $target" }
else { Write-Output "Updated: $target" }

$path = $target.Replace('\', '/')
$cmd = "pwsh -NoProfile -File \`"$path\`""
Write-Output ''
Write-Output 'Hook block for the user settings (~/.claude/settings.json), not for a file in a repository:'
Write-Output ''
Write-Output '{'
Write-Output '  "hooks": {'
Write-Output ('    "SessionStart": [ { "hooks": [ { "type": "command", "command": "' + $cmd + ' session_start" } ] } ],')
Write-Output '    "UserPromptSubmit": ['
Write-Output ('      { "hooks": [ { "type": "command", "command": "' + $cmd + ' journal_stamp -Event prompt" } ] },')
Write-Output ('      { "hooks": [ { "type": "command", "command": "' + $cmd + ' topic_reminder" } ] }')
Write-Output '    ],'
Write-Output ('    "Stop": [ { "hooks": [ { "type": "command", "command": "' + $cmd + ' journal_stamp -Event reply" } ] } ]')
Write-Output '  }'
Write-Output '}'
Write-Output ''
Write-Output 'In a folder without the kit the guard does nothing, so the block may stand in the user settings for all projects.'
