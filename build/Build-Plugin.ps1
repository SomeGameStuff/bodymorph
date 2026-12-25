param([string]$GameData = $env:NEFARAM_GAME_DATA, [string]$MutagenLib = $env:NEFARAM_MUTAGEN_LIB)
$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($GameData) -or [string]::IsNullOrWhiteSpace($MutagenLib)) {
    throw 'Set NEFARAM_GAME_DATA and NEFARAM_MUTAGEN_LIB before generating the plugin.'
}
$project = Join-Path $PSScriptRoot 'PluginBuilder\PluginBuilder.csproj'
& dotnet build $project "-p:MutagenLib=$MutagenLib" --nologo -v:q
if($LASTEXITCODE -ne 0) { throw 'Plugin builder compilation failed.' }
& dotnet (Join-Path $PSScriptRoot 'PluginBuilder\bin\Debug\net9.0\PluginBuilder.dll') (Split-Path $PSScriptRoot) (Join-Path $GameData 'Skyrim.esm')
if($LASTEXITCODE -ne 0) { throw 'Plugin generation failed.' }
