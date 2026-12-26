#requires -Version 7.0
$ErrorActionPreference='Stop'
$step='download'
& python -X utf8 -B (Join-Path $PSScriptRoot 'run.py') $step
if($LASTEXITCODE){throw "C10 步骤 $step 未通过，请保留现场并查阅 README.md"}
