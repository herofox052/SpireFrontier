[CmdletBinding()]
param([switch]$Check)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
$config = [IO.File]::ReadAllText("$PSScriptRoot\local.json") | ConvertFrom-Json
$engine = $config.megaDot
$game = $config.game
$library = "$game\libspine_godot.windows.template_release.x86_64.dll"
$gamePack = "$game\SlayTheSpire2.pck"
$pack = "$PSScriptRoot\artifacts\SpireFrontier\SpireFrontier.pck"
$ext = "$PSScriptRoot\artifacts\preview-spine.gdextension"
foreach ($f in @($engine,$gamePack,$library,$pack)) {
    if (!(Test-Path -LiteralPath $f)) { throw "File missing: $f" }
}
$spec = @('[configuration]', 'entry_symbol = "spine_godot_library_init"', 'compatibility_minimum = "4.1"', '[libraries]', ('windows.x86_64 = "' + $library.Replace('\','/') + '"'))
[IO.File]::WriteAllLines($ext, $spec, (New-Object Text.UTF8Encoding($false)))
$env:DOTNET_ROOT = $config.dotnetRoot
$env:Path = "$env:DOTNET_ROOT;$env:Path"
$launch = @('--main-pack',$pack,'--script',"$PSScriptRoot\tests\preview.gd",'--max-fps','60','--',"$PSScriptRoot\data\cards.csv",$gamePack,$ext)
if ($Check) {
    $launch = @('--headless') + $launch + @('check')
    & $engine @launch | Out-String -Stream
    exit $LASTEXITCODE
}
& $engine @launch
