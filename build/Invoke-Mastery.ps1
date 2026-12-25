# Local Mastery checks. No profile edits. Only -Deploy writes tested files back.
[CmdletBinding()]
param([string[]]$ScriptName, [switch]$Docs, [switch]$Deploy)
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot
$repo = Split-Path $project
$mo = 'C:\Games\nefaram'
$name = '[NoDelete] Bodymorph Alterations - Mastery'
$runtime = "$mo\mods\$name"
$profile = "$mo\profiles\NEF-ORD-Asha-Test"
$jar = "$mo\tools\ReSaver\target\ReSaver.jar"
$job = "$repo\artifacts\bodymorph-checks\$(Get-Date -Format yyyyMMdd-HHmmss-fff)"
function Assert-MasteryTarget {
    if (!(Select-String -LiteralPath "$mo\ModOrganizer.ini" -Pattern '^selected_profile=@ByteArray\(NEF-ORD-Asha-Test\)$') -or
        (Get-Content -LiteralPath "$profile\modlist.txt") -notcontains "+$name" -or
        (Get-Content -LiteralPath "$profile\plugins.txt") -notcontains '*Dollform.esp') { throw 'Expected active Asha test profile, Mastery and Dollform.esp.' }
    if ((Get-FileHash -LiteralPath "$project\Dollform.esp").Hash -ne (Get-FileHash -LiteralPath "$runtime\Dollform.esp").Hash) { throw 'ESP differs. Use the plugin upgrade workflow.' }
    if ($Deploy -and (Get-Process SkyrimSE,skse64_loader -ErrorAction SilentlyContinue)) { throw 'Game running. Deployment skipped.' }
}
function Test-MasteryPex([string]$Folder) {
    & java -cp $jar "$PSScriptRoot\BodymorphPexTests.java" $Folder
    if ($LASTEXITCODE) { throw 'Compiled script tests failed.' }
}
Assert-MasteryTarget
$files = @()
if ($ScriptName) {
    $previous = @($env:NEFARAM_MO2_ROOT, $env:NEFARAM_PAPYRUS_COMPILER)
    try {
        $env:NEFARAM_MO2_ROOT = $mo
        if (!$env:NEFARAM_PAPYRUS_COMPILER) {
            $env:NEFARAM_PAPYRUS_COMPILER = 'C:\Games\steamapps\common\Skyrim Special Edition\Papyrus Compiler\PapyrusCompiler.exe'
        }
        & "$project\Build-And-Validate.ps1" -ScriptName $ScriptName -StageRoot "$job\compiled" -Quiet
    } finally {
        $env:NEFARAM_MO2_ROOT = $previous[0]
        $env:NEFARAM_PAPYRUS_COMPILER = $previous[1]
    }
    $files += @($ScriptName | Sort-Object -Unique | ForEach-Object { "Scripts\$_.pex" })
} else {
    & "$PSScriptRoot\Test-Review.ps1"
}
if ($Docs) { $files += @('PLAYTHROUGH-GUIDE.md','FIELD-TEST.md') }
if (!$files) {
    if ($Deploy) { throw 'Specify -ScriptName or -Docs for deployment.' }
    Test-MasteryPex "$runtime\Scripts"
    return
}
"Stage and backups: $job"
[IO.Directory]::CreateDirectory("$job\candidate\Scripts") | Out-Null
Get-ChildItem -LiteralPath "$runtime\Scripts" -File -Filter '*.pex' | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination "$job\candidate\Scripts"
}
$plan = foreach ($file in $files) {
    $src = if ($file.EndsWith('.pex')) { "$job\compiled\$([IO.Path]::GetFileName($file))" } else { "$project\$file" }
    Copy-Item -LiteralPath $src -Destination "$job\candidate\$file" -Force
    $new = (Get-FileHash -LiteralPath "$job\candidate\$file").Hash
    foreach ($side in @('runtime','project')) {
        $root = if ($side -eq 'runtime') { $runtime } else { $project }
        $target = "$root\$file"
        $old = (Get-FileHash -LiteralPath $target).Hash
        if ($old -ne $new) {
            [pscustomobject]@{ File=$file; Target=$target; Backup="$job\before\$side\$file"; Old=$old; New=$new }
        }
    }
}
Test-MasteryPex "$job\candidate\Scripts"
if (!$plan) { 'All selected files already match.'; return }
if (!$Deploy) { "Dry run. $(@($plan).Count) file changes staged only."; return }
Assert-MasteryTarget
foreach ($entry in $plan) {
    [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($entry.Backup)) | Out-Null
    Copy-Item -LiteralPath $entry.Target -Destination $entry.Backup
    if ((Get-FileHash -LiteralPath $entry.Backup).Hash -ne $entry.Old) { throw "Changed during checks: $($entry.Target)" }
}
$plan | ConvertTo-Json | Set-Content -LiteralPath "$job\manifest.json" -Encoding UTF8
$written = @()
try {
    Assert-MasteryTarget
    foreach ($entry in $plan) {
        if ((Get-FileHash -LiteralPath $entry.Target).Hash -ne $entry.Old) { throw "Concurrent change: $($entry.Target)" }
        $written += $entry
        Copy-Item -LiteralPath "$job\candidate\$($entry.File)" -Destination $entry.Target -Force
        if ((Get-FileHash -LiteralPath $entry.Target).Hash -ne $entry.New) { throw "Copy failed: $($entry.Target)" }
    }
    Test-MasteryPex "$runtime\Scripts"
    "Verified $($written.Count) writes. Backups in $job\before"
} catch {
    foreach ($entry in $written) { Copy-Item -LiteralPath $entry.Backup -Destination $entry.Target -Force }
    throw
}
