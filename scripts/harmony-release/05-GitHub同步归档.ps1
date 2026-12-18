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
$required=@('SIGNED-SHA256SUMS.txt','SIGNING-ACCEPTANCE.md')
foreach($n in $required){if(!(Test-Path (Join-Path $signed $n))){throw "正式签名材料缺失：$n"}}
$apps=@(Get-ChildItem -LiteralPath $signed -File -Filter 'PrivateDocs-0.1.1-*-arm64-release-signed.app')
if($apps.Count -ne 2){throw '需要恰好两份 phone/tablet 签名发行包。'}
$assets=@()
foreach($f in $apps){$assets+=$f.FullName}
$assets+=@((Join-Path $signed 'SIGNED-SHA256SUMS.txt'),(Join-Path $signed 'SIGNING-ACCEPTANCE.md'),(Join-Path $unsigned 'build.log'),(Join-Path $unsigned 'build.exit'),(Join-Path $unsigned 'hvigor-version.txt'),(Join-Path $unsigned 'BUILD-METADATA.txt'),(Join-Path $unsigned 'REMOTE-SHA256SUMS.txt'))
foreach($path in $assets){if(!(Test-Path -LiteralPath $path -PathType Leaf)){throw "缺少发行归档文件：$path"}}
$sum=Join-Path $signed 'SIGNED-SHA256SUMS.txt'
foreach($f in $apps){$hash=(Get-FileHash $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant();if(!(Select-String -LiteralPath $sum -SimpleMatch $hash -Quiet)){throw "签名包哈希未列入清单：$($f.Name)"}}
$report=Join-Path $repo 'docs\C7-HARMONY-RELEASE-ARTIFACTS.md'
if(Test-Path $report){throw 'C7 发行报告已存在；拒绝覆盖历史记录。'}
$lines=@('# WN-003 HarmonyOS 0.1.1 / 2 · 发行候选归档','','- 私有仓库：`'+$c.GithubRepository+'`','- Bundle Name：`online.anwaning.privatedocs.native`','- APP ID：`6917624484363315056`','- 华为 Release 证书 SHA-256：`'+$c.ReleaseCertificateSha256+'`','- 本报告只记录签名验收和归档，不声称真机验收或上架已完成。','','| 文件 | 字节 | SHA-256 |','| --- | ---: | --- |')
foreach($f in $apps){$lines+='| `'+$f.Name+'` | '+$f.Length+' | `'+(Get-FileHash $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant()+'` |'}
$lines+=@('','构建日志、Hvigor 版本、构建元数据、签名验收报告及哈希清单随本私有 GitHub Release 保存。')
$lines|Set-Content -LiteralPath $report -Encoding utf8
$notes=Join-Path $env:TEMP 'wn003-harmony-c7-release-notes.md'
@('# WN-003 HarmonyOS 0.1.1 / 2','','已签名 Release App Pack、构建日志、SHA-256 清单及签名验收记录。设备和商店状态以仓库 C7 报告为准。')|Set-Content -LiteralPath $notes -Encoding utf8
$tag='wn003-harmonyos-0.1.1-build2'
gh release view $tag --repo $c.GithubRepository 2>$null
if($LASTEXITCODE -eq 0){throw "Release $tag 已存在；拒绝覆盖，须先人工比对远端资产。"}
git -C $repo add -- docs/C7-HARMONY-RELEASE-ARTIFACTS.md
git -C $repo commit -m 'Record C7 HarmonyOS signed release candidate'
if($LASTEXITCODE -ne 0){throw 'C7 发行报告提交失败。'}
git -C $repo push origin main
if($LASTEXITCODE -ne 0){throw 'C7 发行报告推送失败。'}
Confirm-RemoteMain
gh release create $tag @assets --repo $c.GithubRepository --title 'HarmonyOS 0.1.1 (2)' --notes-file $notes
if($LASTEXITCODE -ne 0){throw '私有 GitHub Release 上传失败。'}
$readback=Join-Path $env:TEMP ($tag+'-readback')
if(Test-Path $readback){throw '回读临时目录已存在，避免覆盖。'}
New-Item -ItemType Directory -Path $readback|Out-Null
gh release download $tag --repo $c.GithubRepository --dir $readback
if($LASTEXITCODE -ne 0){throw 'GitHub Release 回读下载失败。'}
foreach($path in $assets){$f=Get-Item -LiteralPath $path; $r=Join-Path $readback $f.Name;if(!(Test-Path $r) -or (Get-FileHash $r -Algorithm SHA256).Hash -ne (Get-FileHash $f.FullName -Algorithm SHA256).Hash){throw "远端下载校验失败：$($f.Name)"}}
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
