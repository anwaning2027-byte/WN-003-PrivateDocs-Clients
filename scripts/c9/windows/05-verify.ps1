#requires -Version 7.0
$ErrorActionPreference='Stop'
& (Join-Path $PSScriptRoot '04-sign.ps1') -VerifyOnly
