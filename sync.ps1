# Copy dotfiles between this repo and your home folder (Windows). See README.md.
#   .\sync.ps1 [status|diff|pull|collect|check] [path...]
# Paths are relative to your home folder, e.g. .config/git/config. No paths = every file.
param(
  [ValidateSet('status', 'diff', 'pull', 'collect', 'check')][string]$Command = 'status',
  [Parameter(ValueFromRemainingArguments)][string[]]$Paths
)
$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot
$homeDir = $env:USERPROFILE
$platform = 'windows'
$layers = @('shared', $platform, "hosts/$($env:COMPUTERNAME.ToLower())-$platform")

# Colors only in a terminal, and never when NO_COLOR is set.
# Symbols are built from code points so the file stays plain ASCII.
$useColor = -not [Console]::IsOutputRedirected -and -not $env:NO_COLOR
$esc = [char]27
$arrow = [string][char]0x2192; $dot = [string][char]0x00B7; $check = [string][char]0x2713
function Format-Ansi([string]$Text, [string]$Code) {
  if ($useColor) { "$esc[$($Code)m$Text$esc[0m" } else { $Text }
}
function Format-Tally([int]$N, [string]$Label, [string]$Code) {
  if ($N -gt 0) { Format-Ansi "$N $Label" $Code } else { Format-Ansi "$N $Label" '2' }
}
$stateColor = @{ same = '32'; differs = '33'; missing = '31'; ok = '32'; unlisted = '33' }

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

# Check every path first, so nothing is copied when one of them is wrong.
foreach ($rel in $sel) { if (-not $src.Contains($rel)) { throw "not in an active layer: $rel" } }

# What the selected dotfiles need, from dependencies.conf, and whether it is here.
function Get-Dependency {
  $pluginFile = Join-Path $homeDir '.claude/plugins/installed_plugins.json'
  $installed = if (Test-Path $pluginFile) { Get-Content $pluginFile -Raw } else { '' }
  $listed = @()
  foreach ($line in Get-Content (Join-Path $repo 'dependencies.conf')) {
    if ($line -match '^\s*(#|$)') { continue }
    $file, $type, $need, $fix = $line.Split([char[]]'|', 4) | ForEach-Object { $_.Trim() }
    if ($type -eq 'plugin') { $listed += $need }
    if ($sel -notcontains $file) { continue }
    $ok = switch ($type) {
      'command' { [bool](Get-Command $need -CommandType Application, ExternalScript -ErrorAction SilentlyContinue) }
      'file'    { Test-Path (Join-Path $homeDir $need) }
      'plugin'  { $installed.Contains("`"$need`":") }
      default   { throw "dependencies.conf: unknown type '$type' for $need" }
    }
    [pscustomobject]@{ State = if ($ok) { 'ok' } else { 'missing' }; Need = $need; File = $file; Fix = $fix }
  }
  # Plugins that are switched on here but have no line in dependencies.conf.
  $settings = '.claude/settings.json'
  $path = Join-Path $homeDir $settings
  if ($sel -contains $settings -and (Test-Path $path)) {
    [regex]::Matches((Get-Content $path -Raw), '"([^"\s]+@[^"\s]+)"\s*:\s*true') | ForEach-Object {
      $name = $_.Groups[1].Value
      if ($listed -notcontains $name) {
        [pscustomobject]@{ State = 'unlisted'; Need = $name; File = $settings; Fix = 'add a line for it to dependencies.conf' }
      }
    }
  }
}

if ($Command -eq 'check') {
  $deps = @(Get-Dependency)
  if ($deps.Count -eq 0) { Format-Ansi 'Nothing to check: these files need nothing.' '2' }
  else {
    $w = ($deps | ForEach-Object { $_.Need.Length } | Measure-Object -Maximum).Maximum
    Format-Ansi ('  {0,-8} {1}  {2}' -f 'State', 'Needs'.PadRight($w), 'For') '1'
    foreach ($d in $deps) {
      '  {0} {1}  {2}' -f (Format-Ansi $d.State.PadRight(8) $stateColor[$d.State]), $d.Need.PadRight($w), (Format-Ansi $d.File '2')
      if ($d.State -ne 'ok') { "           fix: $($d.Fix)" }
    }
  }
  $global:LASTEXITCODE = 0
  return
}

if ($Command -eq 'status') {
  $chain = ($layers | ForEach-Object {
    if (Test-Path (Join-Path $repo $_)) { $_ } else { Format-Ansi $_ '2' }
  }) -join " $(Format-Ansi $arrow '2') "
  "$(Format-Ansi 'Layers' '1')  $chain"
  ''
  $w = [Math]::Max(4, ($sel | ForEach-Object Length | Measure-Object -Maximum).Maximum)
  Format-Ansi ('  {0,-8} {1}  {2}' -f 'State', 'File'.PadRight($w), 'Layer') '1'
}

$count = @{ same = 0; differs = 0; missing = 0 }
$done = 0
foreach ($rel in $sel) {
  $layer = $src[$rel]
  $r = Join-Path $repo "$layer/$rel"
  $h = Join-Path $homeDir $rel
  $state = if (-not (Test-Path $h)) { 'missing' }
           elseif ((Get-FileHash $r).Hash -eq (Get-FileHash $h).Hash) { 'same' }
           else { 'differs' }
  $count[$state]++
  switch ($Command) {
    'status' {
      '  {0} {1}  {2}' -f (Format-Ansi $state.PadRight(8) $stateColor[$state]), $rel.PadRight($w), (Format-Ansi $layer '2')
    }
    'diff' {
      if ($state -eq 'differs') {
        $color = if ($useColor) { 'always' } else { 'never' }
        git --no-pager diff --no-index --color=$color -- $r.Replace('\', '/') $h.Replace('\', '/')
        ''; $done++
      }
    }
    'pull' {
      if ($state -ne 'same') {
        New-Item -ItemType Directory -Force (Split-Path $h) | Out-Null
        Copy-Item $r $h -Force
        "  $(Format-Ansi $check '32') pulled     $rel"; $done++
      }
    }
    'collect' {
      if ($state -eq 'differs') {
        Copy-Item $h $r -Force
        "  $(Format-Ansi $check '32') collected  $rel $(Format-Ansi "$arrow $layer" '2')"; $done++
      }
    }
  }
}

switch ($Command) {
  'status' {
    ''
    '  ' + ((Format-Tally $count.same 'same' '32'), (Format-Tally $count.differs 'differ' '33'),
            (Format-Tally $count.missing 'missing' '31') -join " $(Format-Ansi $dot '2') ")
  }
  'diff'    { if (-not $done) { Format-Ansi 'No differences.' '2' } }
  'pull'    {
    if (-not $done) { Format-Ansi 'Nothing to pull: every file is the same.' '2' }
    $n = @(Get-Dependency | Where-Object State -eq 'missing').Count
    if ($n) { Format-Ansi "Missing dependencies: $n. Run .\sync.ps1 check to see them." '33' }
  }
  'collect' { if (-not $done) { Format-Ansi 'Nothing to collect: no file differs.' '2' } }
}

# Called without a command: list the commands below the status.
if (-not $PSBoundParameters.ContainsKey('Command')) {
  ''
  "$(Format-Ansi 'Commands' '1')  .\sync.ps1 <command> [path...]"
  ''
  "  status   $(Format-Ansi "Show whether each file is the same, differs or is missing here" '2')"
  "  diff     $(Format-Ansi "Show what differs between this machine and the repo" '2')"
  "  pull     $(Format-Ansi "Copy files from the repo onto this machine" '2')"
  "  collect  $(Format-Ansi "Copy this machine's files back into the repo" '2')"
  "  check    $(Format-Ansi "Show whether everything the dotfiles need is installed" '2')"
}
$global:LASTEXITCODE = 0
