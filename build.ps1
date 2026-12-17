[CmdletBinding()]
param([switch]$CodeOnly)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Read-SettingsFile([string]$Path) {
    if (!(Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Missing file: $Path" }
    return [IO.File]::ReadAllText($Path) | ConvertFrom-Json
}

function Get-SemanticVersion([string]$Label) {
    if ($Label -notmatch '^v?(\d+\.\d+\.\d+)') { throw "Invalid version: $Label" }
    return [version]$Matches[1]
}

function Get-FileSha256([string]$Path) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $stream = [IO.File]::OpenRead($Path)
        try { return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-', '') }
        finally { $stream.Dispose() }
    } finally { $sha.Dispose() }
}

function Invoke-MegaDot([string[]]$Arguments) {
    $messages = & $config.megaDot --headless @Arguments | Out-String -Stream
    $code = $LASTEXITCODE
    if ($code -ne 0) { throw "MegaDot failed with exit code $code. $messages" }
    return $messages
}

Set-Location -LiteralPath $PSScriptRoot
if (!(Test-Path -LiteralPath "$PSScriptRoot\local.json")) {
    throw 'Copy local.example.json to local.json and edit the local paths first.'
}
$config = Read-SettingsFile "$PSScriptRoot\local.json"
$env:DOTNET_ROOT = $config.dotnetRoot
$env:PATH = "$env:DOTNET_ROOT;$env:PATH"
$env:DOTNET_NOLOGO = '1'
$env:DOTNET_CLI_TELEMETRY_OPTOUT = '1'
$env:DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE = 'true'
if ($config.PSObject.Properties['cacheDir'] -and $config.cacheDir) {
    $env:DOTNET_CLI_HOME = Join-Path $config.cacheDir 'dotnet-home'
    $env:NUGET_PACKAGES = Join-Path $config.cacheDir 'nuget'
    $env:NUGET_HTTP_CACHE_PATH = Join-Path $config.cacheDir 'http'
}
$dotnet = Join-Path $env:DOTNET_ROOT 'dotnet.exe'
$env:STS2_GAME = $config.game
$env:STS2_BASELIB = $config.baseLib
$game = Read-SettingsFile "$env:STS2_GAME\release_info.json"
$base = Read-SettingsFile "$env:STS2_BASELIB\BaseLib.json"
$manifest = Read-SettingsFile "$PSScriptRoot\SpireFrontier.json"
$required = @($manifest.dependencies | Where-Object { $_.id -eq 'BaseLib' })
if ($base.id -ne 'BaseLib' -or $required.Count -ne 1 -or
    (Get-SemanticVersion $base.version) -lt (Get-SemanticVersion $required[0].min_version)) {
    throw 'Check the installed BaseLib version and the dependency in SpireFrontier.json.'
}
if ((Get-SemanticVersion $game.version) -lt (Get-SemanticVersion $manifest.min_game_version)) {
    throw "Game version $($game.version) is older than $($manifest.min_game_version)."
}
if ($manifest.id -ne 'SpireFrontier' -or !$manifest.has_pck -or !$manifest.has_dll -or
    $manifest.affects_gameplay -ne $true) { throw 'Check the gameplay mod manifest.' }
$data = Join-Path $config.game 'data_sts2_windows_x86_64'
foreach ($path in @($dotnet, "$data\sts2.dll", "$data\0Harmony.dll", "$data\GodotSharp.dll",
                    "$env:STS2_BASELIB\BaseLib.dll", "$env:STS2_BASELIB\BaseLib.pck")) {
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing dependency: $path" }
}
Write-Host "Game $($game.version) [$($game.commit)] | BaseLib $($base.version) | Mod $($manifest.version)"
$version = Get-SemanticVersion $manifest.version
& $dotnet build SpireFrontier.sln -c Release --nologo "-p:Version=$version"
if ($LASTEXITCODE -ne 0) { throw 'C# compilation failed.' }
if ($CodeOnly) { exit 0 }

if (!(Test-Path -LiteralPath $config.megaDot -PathType Leaf)) { throw 'Check megaDot in local.json.' }
$editor = (& $config.megaDot --version | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $editor -notmatch '4\.5\.1') { throw "Check MegaDot version: $editor" }
$artifacts = Join-Path $PSScriptRoot 'artifacts'
$package = Join-Path $artifacts 'SpireFrontier'
$null = New-Item -ItemType Directory -Force -Path $package
$pack = Join-Path $artifacts 'preview.pck'
if (Test-Path -LiteralPath $pack) { Remove-Item -LiteralPath $pack }
Write-Host "Exporting and checking resources with MegaDot $editor ..."
$null = Invoke-MegaDot @('--path', "$PSScriptRoot\assets", '--import')
$null = Invoke-MegaDot @('--path', "$PSScriptRoot\assets", '--export-pack', 'ModResources', $pack)
if (!(Test-Path -LiteralPath $pack -PathType Leaf)) { throw 'Pack was not exported.' }
$check = Invoke-MegaDot @('--main-pack', $pack, '--script', "$PSScriptRoot\scripts\check_pack.gd")
if (($check -join ' ') -notmatch 'SpireFrontier pack check OK') { throw 'Resource smoke test failed.' }
$names = @('SpireFrontier.json', 'SpireFrontier.dll', 'SpireFrontier.pck', 'cards.csv')
$extra = @(Get-ChildItem -LiteralPath $package -Force | Where-Object { $_.Name -notin $names })
if ($extra.Count) { throw "Unexpected files in $package. Review before packaging." }
Copy-Item -LiteralPath "$PSScriptRoot\SpireFrontier.json" -Destination $package -Force
Copy-Item -LiteralPath "$PSScriptRoot\src\bin\Release\net9.0\SpireFrontier.dll" -Destination $package -Force
Move-Item -LiteralPath $pack -Destination "$package\SpireFrontier.pck" -Force
Copy-Item -LiteralPath "$PSScriptRoot\data\cards.csv" -Destination $package -Force
$report = @(
    "Game $($game.version) ($($game.commit))"
    "BaseLib $($base.version)"
    "Mod $($manifest.version)"
    "MegaDot $editor"
    foreach ($item in $names) { "$item SHA256 $(Get-FileSha256 (Join-Path $package $item))" }
)
$report | Set-Content -LiteralPath "$artifacts\compatibility.txt" -Encoding ASCII
Write-Host "Verified $package. The Steam install was not changed."
