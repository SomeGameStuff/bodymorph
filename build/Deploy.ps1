param([string]$Mo2Root = $env:NEFARAM_MO2_ROOT)
$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($Mo2Root)) { throw 'Set NEFARAM_MO2_ROOT or pass -Mo2Root.' }
$projectRoot = Split-Path $PSScriptRoot
$modName = '[NoDelete] Bodymorph Alterations'
$oldOverrideNames = @('[NoDelete] Bodymorph Alterations - Review Fixes', '[NoDelete] Bodymorph Alterations - Playtest Update')
$modsRoot = [IO.Path]::GetFullPath((Join-Path $Mo2Root 'mods'))
$runtime = Join-Path $modsRoot $modName
$profile = Join-Path $Mo2Root 'profiles\NEFARAM'
$modlist = Join-Path $profile 'modlist.txt'
if (Get-Process SkyrimSE,ModOrganizer -ErrorAction SilentlyContinue) { throw 'Close Skyrim and MO2 before updating Bodymorph.' }
if ((Get-Content -Raw -LiteralPath (Join-Path $Mo2Root 'ModOrganizer.ini')) -notmatch 'selected_profile=@ByteArray\(NEFARAM\)') { throw 'NEFARAM is not the selected profile.' }
if ((Get-Content -LiteralPath (Join-Path $profile 'plugins.txt')) -notcontains '*Dollform.esp') { throw 'Dollform.esp is not enabled.' }
$before = [IO.File]::ReadAllLines($modlist)
if ($before -notcontains "+$modName") { throw 'The existing Bodymorph mod is not enabled.' }
if (!(Test-Path -LiteralPath (Join-Path $runtime 'Dollform.esp'))) { throw 'The existing mod installation was not found.' }
$installedPluginHash = (Get-FileHash -LiteralPath (Join-Path $runtime 'Dollform.esp')).Hash
$projectPluginHash = (Get-FileHash -LiteralPath (Join-Path $projectRoot 'Dollform.esp')).Hash
if ($installedPluginHash -ne $projectPluginHash) {
    $compatibility = Join-Path $PSScriptRoot 'PluginCompatibility.json'
    if (!(Test-Path -LiteralPath $compatibility)) { throw 'The installed ESP differs and no validated upgrade manifest exists.' }
    $allowed = (Get-Content -Raw -LiteralPath $compatibility | ConvertFrom-Json).AllowedInstalledHashes
    if ($allowed -notcontains $installedPluginHash -or $allowed -notcontains $projectPluginHash) {
        throw 'The installed ESP differs from all validated upgrade versions.'
    }
}
$originalHash = (Get-FileHash -LiteralPath $modlist).Hash
$files = [Collections.Generic.List[string]]::new()
$sourceScripts = @(Get-ChildItem -LiteralPath (Join-Path $projectRoot 'Source\Scripts') -Filter '*.psc')
if ($sourceScripts.Count -eq 0) { throw 'No source scripts found; refusing to deploy an incomplete project.' }
foreach ($sourceScript in $sourceScripts) {
    $compiledName = [IO.Path]::ChangeExtension($sourceScript.Name, '.pex')
    $files.Add("Scripts\$compiledName")
    # Keep already-installed source copies consistent without adding a source tree.
    $source = 'Source\Scripts\' + $sourceScript.Name
    if (Test-Path -LiteralPath (Join-Path $runtime $source)) { $files.Add($source) }
}
$files.Add('README.md')
$files.Add('Dollform_CID.ini')
$files.Add('BodymorphStartMCM.txt')
$files.Add('BODYMORPH_ALTERATIONS_PLAN.md')
$files.Add('REVIEW-2026-10-24.md')
$files.Add('PLAYTHROUGH-GUIDE.md')
$files.Add('Dollform.esp')
$files.Add('SEQ\Dollform.seq')
foreach ($folder in @('Textures','SKSE')) {
    $folderRoot = Join-Path $projectRoot $folder
    foreach ($file in Get-ChildItem -LiteralPath $folderRoot -Recurse -File) {
        if ($file.Name -eq 'UserPreset.json') { continue }
        $files.Add($file.FullName.Substring($projectRoot.Length + 1))
    }
}
foreach ($relative in $files) {
    if (!(Test-Path -LiteralPath (Join-Path $projectRoot $relative))) { throw "Missing project file: $relative" }
}
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupRoot = [IO.Path]::GetFullPath((Join-Path (Split-Path $projectRoot) "artifacts\bodymorph-install-backups\$stamp"))
New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null
Copy-Item -LiteralPath $modlist -Destination (Join-Path $profile "modlist.before-bodymorph-consolidation.$stamp.txt")
foreach ($relative in $files) {
    $target = Join-Path $runtime $relative
    if (Test-Path -LiteralPath $target) {
        $backup = Join-Path $backupRoot "OriginalMod\$relative"
        New-Item -ItemType Directory -Path (Split-Path $backup) -Force | Out-Null
        Copy-Item -LiteralPath $target -Destination $backup
    }
    $source = Join-Path $projectRoot $relative
    New-Item -ItemType Directory -Path (Split-Path $target) -Force | Out-Null
    Copy-Item -LiteralPath $source -Destination $target -Force
    if ((Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $target).Hash) { throw "Copy verification failed: $relative" }
}
if ((Get-FileHash -LiteralPath $modlist).Hash -ne $originalHash) { throw 'The modlist changed during deployment; the override has not been removed.' }
$after = @($before | Where-Object { $entry = $_; !($oldOverrideNames | Where-Object { $entry -eq "+$_" -or $entry -eq "-$_" }) })
[IO.File]::WriteAllLines($modlist, $after, [Text.UTF8Encoding]::new($false))
foreach ($oldOverrideName in $oldOverrideNames) {
    $oldOverride = [IO.Path]::GetFullPath((Join-Path $modsRoot $oldOverrideName))
    if (!(Test-Path -LiteralPath $oldOverride)) { continue }
    # Check both resolved absolute paths before moving the complete override.
    $resolvedOverride = (Resolve-Path -LiteralPath $oldOverride).Path
    $archive = [IO.Path]::GetFullPath((Join-Path $backupRoot "RemovedOverrides\$oldOverrideName"))
    if ($resolvedOverride -ne $oldOverride -or
        !$resolvedOverride.StartsWith($modsRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase) -or
        !$archive.StartsWith($backupRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Override archive paths failed validation.'
    }
    New-Item -ItemType Directory -Path (Split-Path $archive) -Force | Out-Null
    Move-Item -LiteralPath $resolvedOverride -Destination $archive
}
Write-Output "Updated the existing $modName installation and archived the temporary overrides. Backups: $backupRoot"