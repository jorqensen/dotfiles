# Copy dotfiles between this repo and your home folder (Windows). See README.md.
#   .\sync.ps1 [status|diff|pull|collect] [path...]
# Paths are relative to your home folder, e.g. .config/git/config. No paths = every file.
param(
  [ValidateSet('status', 'diff', 'pull', 'collect')][string]$Command = 'status',
  [Parameter(ValueFromRemainingArguments)][string[]]$Paths
)
$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot
$homeDir = $env:USERPROFILE
$platform = 'windows'
$layers = @('shared', $platform, "hosts/$($env:COMPUTERNAME.ToLower())-$platform")

# Every file in the active layers; a later layer overrides an earlier one.
$src = [ordered]@{}
foreach ($layer in $layers) {
  $dir = Join-Path $repo $layer
  if (-not (Test-Path $dir)) { continue }
  Get-ChildItem $dir -Recurse -File -Force | Sort-Object FullName | ForEach-Object {
    $src[$_.FullName.Substring($dir.Length + 1).Replace('\', '/')] = $layer
  }
}

$sel = @($Paths | Where-Object { $_ } | ForEach-Object {
  $p = $_.Replace('\', '/')
  $hp = $homeDir.Replace('\', '/') + '/'
  if ($p.StartsWith($hp, 'OrdinalIgnoreCase')) { $p = $p.Substring($hp.Length) }
  if ($p.StartsWith('~/')) { $p = $p.Substring(2) }
  $p
})
if ($sel.Count -eq 0) { $sel = @($src.Keys) }

if ($Command -eq 'status') { "layers: $($layers -join ' ')" }
foreach ($rel in $sel) {
  if (-not $src.Contains($rel)) { throw "not in an active layer: $rel" }
  $r = Join-Path $repo "$($src[$rel])/$rel"
  $h = Join-Path $homeDir $rel
  $state = if (-not (Test-Path $h)) { 'missing' }
           elseif ((Get-FileHash $r).Hash -eq (Get-FileHash $h).Hash) { 'same' }
           else { 'differs' }
  switch ($Command) {
    'status'  { '{0,-8} {1,-45} {2}' -f $state, $rel, $src[$rel] }
    'diff'    { if ($state -eq 'differs') { git --no-pager diff --no-index -- $r.Replace('\', '/') $h.Replace('\', '/') } }
    'pull'    { if ($state -ne 'same') {
                  New-Item -ItemType Directory -Force (Split-Path $h) | Out-Null
                  Copy-Item $r $h -Force; "pulled    $rel" } }
    'collect' { if ($state -eq 'differs') { Copy-Item $h $r -Force; "collected $rel -> $($src[$rel])" } }
  }
}
$global:LASTEXITCODE = 0
