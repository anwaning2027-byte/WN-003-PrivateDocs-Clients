#requires -Version 7.0
param([string]$ConfigPath = (Join-Path $PSScriptRoot 'config.local.json'),[switch]$UploadReleasePacks)
$ErrorActionPreference='Stop'; Set-StrictMode -Version Latest
$c=Get-Content -LiteralPath $ConfigPath -Raw|ConvertFrom-Json
$repo=(Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$remote=(git -C $repo remote get-url origin).Trim()
if($remote -notmatch 'github\.com[:/]anwaning2027-byte/WN-003-PrivateDocs-Clients(\.git)?$'){throw 'Git remote 与批准的私有客户端仓库不一致。'}
$visibility=gh repo view $c.GithubRepository --json visibility --jq .visibility
if($LASTEXITCODE -ne 0 -or $visibility.Trim() -ne 'PRIVATE'){throw '目标 GitHub 仓库不是可确认的 PRIVATE。'}
gh auth status --hostname github.com
if($LASTEXITCODE -ne 0){throw 'GitHub CLI 当前未通过认证。'}
function Confirm-RemoteMain {
  git -C $repo fetch origin main
  if($LASTEXITCODE -ne 0){throw '读取远端 main 失败。'}
  $head=(git -C $repo rev-parse HEAD).Trim(); $origin=(git -C $repo rev-parse origin/main).Trim()
  if($head -ne $origin){throw '本地与远端 main 未对齐。'}
  Write-Host "本地与远端 main 回读一致：$head"
}
$status=git -C $repo status --porcelain=v1
if($LASTEXITCODE -ne 0 -or $status){throw '请先提交并同步源码；拒绝自动暂存未知文件。'}
Confirm-RemoteMain
if(!$UploadReleasePacks){Write-Host '源码私有仓库同步和回读通过；未上传发行包。'; return}
$signed=[string]$c.LocalSignedDirectory; $unsigned=[string]$c.LocalUnsignedDirectory
$required=@('SIGNED-SHA256SUMS.txt','C7-PRIVATE-ARCHIVE-SHA256SUMS.txt','SIGNING-ACCEPTANCE.md')
foreach($n in $required){if(!(Test-Path (Join-Path $signed $n))){throw "正式签名材料缺失：$n"}}
$deviceAcceptance=Join-Path $repo 'docs\C7-DEVICE-ACCEPTANCE.md'
if(!(Test-Path -LiteralPath $deviceAcceptance)){throw '缺少所有者确认的 C7 真机验收记录。'}
$provenance=Join-Path $repo 'docs\C7-PROVENANCE.md'
if(!(Test-Path -LiteralPath $provenance)){throw '缺少脱敏 C7 溯源记录。'}
$remoteSums=Join-Path $unsigned 'REMOTE-SHA256SUMS.txt'
if(!(Test-Path -LiteralPath $remoteSums)){$remoteSums=Join-Path $unsigned 'SHA256SUMS.txt'}
$apps=@(Get-ChildItem -LiteralPath $signed -File -Filter 'PrivateDocs-0.1.1-*-arm64-release-signed.app')
if($apps.Count -ne 2){throw '需要恰好两份 phone/tablet 签名发行包。'}
$assets=@()
foreach($f in $apps){$assets+=$f.FullName}
$assets+=@((Join-Path $signed 'SIGNED-SHA256SUMS.txt'),(Join-Path $signed 'C7-PRIVATE-ARCHIVE-SHA256SUMS.txt'),(Join-Path $signed 'SIGNING-ACCEPTANCE.md'),$deviceAcceptance,$provenance,(Join-Path $unsigned 'build.log'),(Join-Path $unsigned 'build.exit'),(Join-Path $unsigned 'hvigor-version.txt'),(Join-Path $unsigned 'BUILD-METADATA.txt'),$remoteSums)
foreach($path in $assets){if(!(Test-Path -LiteralPath $path -PathType Leaf)){throw "缺少发行归档文件：$path"}}
$sum=Join-Path $signed 'SIGNED-SHA256SUMS.txt'
foreach($f in $apps){$hash=(Get-FileHash $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant();if(!(Select-String -LiteralPath $sum -SimpleMatch $hash -Quiet)){throw "签名包哈希未列入清单：$($f.Name)"}}
$archiveSum=Join-Path $signed 'C7-PRIVATE-ARCHIVE-SHA256SUMS.txt'
foreach($f in $apps){$hash=(Get-FileHash $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant();$expectedLine="$hash  $($f.Name)";if(!(Select-String -LiteralPath $archiveSum -SimpleMatch $expectedLine -Quiet)){throw "私有归档相对路径清单缺少准确条目：$($f.Name)"}}
$report=Join-Path $repo 'docs\C7-HARMONY-RELEASE-ARTIFACTS.md'
$toolCommit=(git -C $repo rev-parse HEAD).Trim()
$reportLines=[Collections.Generic.List[string]]::new()
$reportLines.Add('# WN-003 HarmonyOS 0.1.1 / 2 · 私有发行归档')
$reportLines.Add('')
$reportLines.Add("- 私有仓库：``$($c.GithubRepository)``")
$reportLines.Add('- Bundle Name：`online.anwaning.privatedocs.native`')
$reportLines.Add('- APP ID：`6917624484363315056`')
$reportLines.Add("- 华为 Release 证书 SHA-256：``$($c.ReleaseCertificateSha256)``")
$reportLines.Add('- 实际构建源码提交：`3e19643f95802d4c5e04c0838462d9c49b9f98b6`（tag target 固定该提交）。')
$reportLines.Add("- 发行工具/文档提交：``$toolCommit``；与安装包源码基线分开。")
$reportLines.Add('- 手机和平板完整 P0 矩阵：所有者报告通过；设备型号/系统版本未提供，详情见 C7-DEVICE-ACCEPTANCE.md。')
$reportLines.Add('- AppGallery Connect：手机已通过预审并提交，当前等待审核；不表示已审核通过或正式上架。平板提交状态未提供。')
$reportLines.Add('- GitHub Release 使用 `.app.zip` 文件名存放原始 App Pack 字节；下载后移除末尾 `.zip` 即恢复 `.app`。')
$reportLines.Add('')
$reportLines.Add('| 文件 | 字节 | SHA-256 |')
$reportLines.Add('| --- | ---: | --- |')
foreach($f in $apps){$appHash=(Get-FileHash $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant();$reportLines.Add("| ``$($f.Name)`` | $($f.Length) | ``$appHash`` |")}
$reportLines.Add('')
$reportLines.Add('构建日志、Hvigor 版本、构建元数据、签名验收报告、溯源说明及哈希清单随本私有 GitHub Release 保存。')
if(Test-Path -LiteralPath $report){$existingReport=Get-Content -LiteralPath $report -Raw -Encoding utf8;foreach($f in $apps){$expectedHash=(Get-FileHash $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant();if($existingReport -notmatch [regex]::Escape($expectedHash)){throw '已有 C7 发行报告与本机候选包哈希不一致；拒绝覆盖历史记录。'}}}else{[IO.File]::WriteAllText($report,($reportLines -join "`n")+"`n",[Text.UTF8Encoding]::new($false))}
$notes=Join-Path $env:TEMP 'wn003-harmony-c7-release-notes.md'
@('# WN-003 HarmonyOS 0.1.1 / 2 · Private archive','','phone/tablet signed App Packs, build evidence, SHA-256 manifests and owner-reported full P0 device acceptance. AppGallery phone status: waiting for review. This private repository archive does not mean AppGallery review or publishing is complete.','GitHub blocks the .app extension. Each App Pack is uploaded byte-for-byte with a .app.zip suffix; remove only the final .zip suffix after download to restore the original .app filename.')|Set-Content -LiteralPath $notes -Encoding utf8
$tag='wn003-harmonyos-0.1.1-build2'
$sourceCommit='3e19643f95802d4c5e04c0838462d9c49b9f98b6'
$existingReleaseJson=gh release view $tag --repo $c.GithubRepository --json tagName,targetCommitish 2>$null
$releaseExists=$LASTEXITCODE -eq 0
if($releaseExists){$existingRelease=$existingReleaseJson|ConvertFrom-Json;if($existingRelease.tagName -ne $tag -or $existingRelease.targetCommitish -ne $sourceCommit){throw '同名 Release 的 tag/source commit 与冻结基线不符；拒绝更改。'}}
git -C $repo add -- docs/C7-HARMONY-RELEASE-ARTIFACTS.md
$reportChanges=git -C $repo status --porcelain=v1 -- docs/C7-HARMONY-RELEASE-ARTIFACTS.md
if($reportChanges){git -C $repo commit -m 'Record C7 HarmonyOS signed release candidate';if($LASTEXITCODE -ne 0){throw 'C7 发行报告提交失败。'};git -C $repo push origin main;if($LASTEXITCODE -ne 0){throw 'C7 发行报告推送失败。'};Confirm-RemoteMain}
git -C $repo cat-file -e "$sourceCommit^{commit}"
if($LASTEXITCODE -ne 0){throw 'C7 实际构建源码提交对象不可用；拒绝创建 Release tag。'}
$uploadDir=Join-Path $env:TEMP ($tag+'-upload-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $uploadDir|Out-Null
$uploadAssets=@()
foreach($path in $assets){$f=Get-Item -LiteralPath $path;if($f.Extension -eq '.app'){$upload=Join-Path $uploadDir ($f.Name+'.zip');Copy-Item -LiteralPath $f.FullName -Destination $upload;if((Get-FileHash $upload -Algorithm SHA256).Hash -ne (Get-FileHash $f.FullName -Algorithm SHA256).Hash){throw "App Pack 上传暂存副本字节不一致：$($f.Name)"};$uploadAssets+=$upload}else{$uploadAssets+=$path}}
if(!$releaseExists){gh release create $tag @uploadAssets --repo $c.GithubRepository --target $sourceCommit --title 'HarmonyOS 0.1.1 (2) · 私有发行归档' --notes-file $notes;if($LASTEXITCODE -ne 0){throw '私有 GitHub Release 上传失败。'}}
$readback=Join-Path $env:TEMP ($tag+'-readback-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $readback|Out-Null
gh release download $tag --repo $c.GithubRepository --dir $readback
if($LASTEXITCODE -ne 0){throw 'GitHub Release 回读下载失败。'}
foreach($path in $assets){$f=Get-Item -LiteralPath $path; $downloadName=if($f.Extension -eq '.app'){$f.Name+'.zip'}else{$f.Name};$r=Join-Path $readback $downloadName;if(!(Test-Path $r)){throw "远端下载缺失：$downloadName"};if($f.Extension -eq '.app'){$restored=Join-Path $readback $f.Name;if(Test-Path $restored){throw "恢复文件名已存在，拒绝覆盖：$($f.Name)"};Move-Item -LiteralPath $r -Destination $restored;$r=$restored};if((Get-FileHash $r -Algorithm SHA256).Hash -ne (Get-FileHash $f.FullName -Algorithm SHA256).Hash){throw "远端下载校验失败：$($f.Name)"}}
Add-Content -LiteralPath $report -Value "`nGitHub Release ``$tag`` 已重新下载；所有附件 SHA-256 与本地一致。"
$handoff=Join-Path $repo 'docs\HANDOFF.md'
Add-Content -LiteralPath $handoff -Value "`n## C7 签名包归档`n`n私有 Release ``$tag`` 已回读校验。手机、平板包的设备验收仍由所有者执行；未据此标记为上架。"
git -C $repo add -- docs/C7-HARMONY-RELEASE-ARTIFACTS.md docs/HANDOFF.md
git -C $repo commit -m 'Record C7 private release read-back verification'
if($LASTEXITCODE -ne 0){throw '回读结果提交失败。'}
git -C $repo push origin main
if($LASTEXITCODE -ne 0){throw '回读结果推送失败。'}
Confirm-RemoteMain
Write-Host "私有 Release 与源码交接已同步、重新下载并逐文件校验：$tag"
