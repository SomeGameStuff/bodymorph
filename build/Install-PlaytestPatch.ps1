param([string]$Mo2Root = $env:NEFARAM_MO2_ROOT)
# Compatibility entry point. The user requested one consolidated Bodymorph mod.
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'Deploy.ps1') -Mo2Root $Mo2Root