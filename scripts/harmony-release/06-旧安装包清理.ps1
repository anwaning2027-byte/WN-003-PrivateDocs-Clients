#requires -Version 7.0
param([string]$ConfigPath = (Join-Path $PSScriptRoot 'config.local.json'),[switch]$Execute,[string]$Confirmation='')
$ErrorActionPreference='Stop'; Set-StrictMode -Version Latest
$c=Get-Content -LiteralPath $ConfigPath -Raw|ConvertFrom-Json
$roots=@([string]$c.LegacySignedC5Directory,[string]$c.LegacyUnsignedC5Directory)
$candidates=@()
foreach($root in $roots){
  if(!(Test-Path -LiteralPath $root -PathType Container)){continue}
  $full=(Resolve-Path -LiteralPath $root).Path
  if($full -notmatch '\\HarmonyOS\\WN-003\\Release\\(Signed|Unsigned)\\2026-12-16-C5-Phone-Tablet$'){throw "清理路径不在精确白名单内：$full"}
  if((Get-Item -LiteralPath $full).Attributes -band [IO.FileAttributes]::ReparsePoint){throw "清理根目录为重解析点，停止：$full"}
  $candidates+=Get-ChildItem -LiteralPath $full -File | Where-Object { $_.Name -match '^PrivateDocs-C5-0\.1\.0-(phone|tablet)-arm64-release-(signed|unsigned)\.(app|hap)$' }
}
if(!$candidates){Write-Host '没有找到白名单内的旧 C5 安装包。'; return}
Write-Host '待清理预览（本脚本默认只预览）：'
$candidates|ForEach-Object{if($_.Attributes -band [IO.FileAttributes]::ReparsePoint){throw "候选文件为重解析点，停止：$($_.FullName)"};[pscustomobject]@{FullName=$_.FullName;Length=$_.Length;SHA256=(Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()}}|Format-Table -AutoSize
if(!$Execute){Write-Host '未删除任何文件。仅在新版签名、真机验收、GitHub 回读和恢复校验全部通过后，才可显式执行。'; return}
if($Confirmation -cne 'DELETE_OLD_C5_HARMONY_PACKS_AFTER_C7_ACCEPTANCE'){throw '确认短语不匹配；未删除文件。'}
if(!(Test-Path -LiteralPath ([string]$c.LocalSignedDirectory)) -or !(Test-Path -LiteralPath (Join-Path $c.LocalSignedDirectory 'SIGNED-SHA256SUMS.txt'))){throw '缺少 C7 签名包或验收清单。'}
foreach($device in @('phone','tablet')){$f=Join-Path $c.LocalSignedDirectory "PrivateDocs-0.1.1-$device-arm64-release-signed.app";if(!(Test-Path $f)){throw "缺少 C7 $device 签名包。"}}
if(!(Test-Path (Join-Path $c.LocalSignedDirectory 'OWNER-DEVICE-ACCEPTED.txt')) -or !(Test-Path (Join-Path $c.LocalSignedDirectory 'GITHUB-RESTORE-VERIFIED.txt'))){throw '缺少所有者真机验收及 GitHub 下载恢复校验标记。'}
foreach($f in $candidates){if($f.DirectoryName -notin $roots){throw '候选路径发生变化，停止清理。'};if($f.Name -notmatch '^PrivateDocs-C5-0\.1\.0-'){throw '文件名超出清理白名单。'}}
foreach($f in $candidates){Remove-Item -LiteralPath $f.FullName -Force}
Write-Host "已删除 $($candidates.Count) 个旧 C5 安装包。仅删除白名单内文件，不递归删除目录。"
