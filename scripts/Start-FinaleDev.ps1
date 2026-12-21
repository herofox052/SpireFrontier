# Launch a disposable campaign with a local game installation and an exported mod.
# No writes to Steam, the live mod directory, or an existing trial.
[CmdletBinding()]
param(
    [ValidateRange(0,16)][int]$Fight,
    [string]$TrialDir,
    [switch]$PrepareOnly
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$root = Split-Path -Parent $PSScriptRoot
$config = [IO.File]::ReadAllText((Join-Path $root 'local.json')) | ConvertFrom-Json
$game = (Resolve-Path -LiteralPath $config.game).Path
$base = (Resolve-Path -LiteralPath $config.baseLib).Path
$package = Join-Path $root 'artifacts\SpireFrontier'
$modFiles = @('SpireFrontier.json','SpireFrontier.dll','SpireFrontier.pck','cards.csv')
$baseFiles = @('BaseLib.json','BaseLib.dll','BaseLib.pck')
$runtime = @(
    'SlayTheSpire2.exe','SlayTheSpire2.pck','release_info.json',
    'crashpad_handler.exe','crashpad_wer.dll','fmod.dll','fmodstudio.dll',
    'libGodotFmod.windows.template_release.x86_64.dll','libsentry.windows.release.x86_64.dll',
    'libspine_godot.windows.template_release.x86_64.dll'
)
$data = 'data_sts2_windows_x86_64'

if (!$TrialDir) {
    # A changed build gets a fresh directory, so a running copy is never replaced.
    $parts = @((Join-Path $game 'release_info.json'),(Join-Path $base 'BaseLib.json'))
    foreach ($file in $modFiles) { $parts += Join-Path $package $file }
    $stamp = ((Get-FileHash -Algorithm SHA256 -LiteralPath $parts).Hash | ForEach-Object { $_.Substring(0,8) }) -join ''
    $cache = if ($config.PSObject.Properties['cacheDir'] -and $config.cacheDir) { $config.cacheDir } else { Join-Path $root 'artifacts' }
    $TrialDir = Join-Path $cache "FinaleTrial-$stamp"
}
$TrialDir = [IO.Path]::GetFullPath($TrialDir).TrimEnd('\')
if ($TrialDir -eq $game -or $TrialDir.StartsWith("$game\",[StringComparison]::OrdinalIgnoreCase)) {
    throw 'The trial directory must be outside the game installation.'
}
$exe = Join-Path $TrialDir 'SlayTheSpire2.exe'
$override = Join-Path $TrialDir 'override.cfg'
if (!(Test-Path -LiteralPath $TrialDir)) {
    foreach ($source in @($game,$base,$package)) {
        $list = if ($source -eq $game) { $runtime + @("$data\sts2.dll") } elseif ($source -eq $base) { $baseFiles } else { $modFiles }
        foreach ($file in $list) {
            if (!(Test-Path -LiteralPath (Join-Path $source $file) -PathType Leaf)) { throw "Missing $source\$file" }
        }
    }
    $null = New-Item -Path $TrialDir -ItemType Directory
    foreach ($file in $runtime) {
        $from = Join-Path $game $file
        $to = Join-Path $TrialDir $file
        # Only the big, read-only asset pack is shared, never DLLs or config.
        if ($file -eq 'SlayTheSpire2.pck' -and [IO.Path]::GetPathRoot($game) -eq [IO.Path]::GetPathRoot($TrialDir)) {
            try {
                $null = New-Item -ItemType HardLink -Path $to -Target $from
                continue
            } catch { Write-Verbose 'Hard links unavailable. Copying the asset pack.' }
        }
        Copy-Item -LiteralPath $from -Destination $to
    }
    Copy-Item -LiteralPath (Join-Path $game $data) -Destination (Join-Path $TrialDir $data) -Recurse
    $libDest = New-Item -ItemType Directory -Path (Join-Path $TrialDir 'mods\BaseLib')
    $modDest = New-Item -ItemType Directory -Path (Join-Path $TrialDir 'mods\SpireFrontier')
    foreach ($file in $baseFiles) { Copy-Item -LiteralPath (Join-Path $base $file) -Destination $libDest.FullName }
    foreach ($file in $modFiles) { Copy-Item -LiteralPath (Join-Path $package $file) -Destination $modDest.FullName }
    [IO.File]::WriteAllText($override,@"
[application]
config/use_custom_user_dir=true
config/custom_user_dir_name="SpireFrontier-FinaleTrial"
[display]
window/size/mode=0
window/size/window_width_override=1440
window/size/window_height_override=810
"@,[Text.Encoding]::ASCII)
}

$settings = [IO.File]::ReadAllText($override)
if ($settings -notmatch '(?m)^config/use_custom_user_dir=true\r?$' -or
    $settings -notmatch '(?m)^config/custom_user_dir_name="SpireFrontier-Finale[A-Za-z0-9_-]*"\r?$') {
    throw 'The existing directory is not an isolated SpireFrontier finale trial.'
}
foreach ($file in ($runtime + @("$data\sts2.dll") + @($modFiles | ForEach-Object { "mods\SpireFrontier\$_" }) + @($baseFiles | ForEach-Object { "mods\BaseLib\$_" }))) {
    if (!(Test-Path -LiteralPath (Join-Path $TrialDir $file) -PathType Leaf)) { throw "Incomplete trial: $file" }
}
if ($PrepareOnly) { Write-Output $TrialDir; return }
$flags = @('--force-steam','off','--windowed','--resolution','1440x810','--sf-finale-dev')
if ($PSBoundParameters.ContainsKey('Fight')) { $flags += "--sf-fight=$Fight" }
Start-Process -FilePath $exe -WorkingDirectory $TrialDir -ArgumentList $flags -WindowStyle Normal -PassThru
