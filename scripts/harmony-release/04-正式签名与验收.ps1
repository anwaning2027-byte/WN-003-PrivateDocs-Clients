#requires -Version 7.0
param([string]$ConfigPath = (Join-Path $PSScriptRoot 'config.local.json'))
$ErrorActionPreference='Stop'; Set-StrictMode -Version Latest
$c=Get-Content -LiteralPath $ConfigPath -Raw|ConvertFrom-Json
$repo=(Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$unsigned=[string]$c.LocalUnsignedDirectory; $signed=[string]$c.LocalSignedDirectory
foreach($p in @($c.JavaExe,$c.SigningToolJar,$c.ReleaseKeystore,$c.ReleaseCertificate,$c.ReleaseProfile)) { if(!(Test-Path -LiteralPath $p -PathType Leaf)){throw "签名所需文件缺失：$p"} }
if(!(Test-Path -LiteralPath (Join-Path $unsigned 'SHA256SUMS.txt'))){throw '请先完成 03 回传，缺少云端 SHA256SUMS.txt。'}
New-Item -ItemType Directory -Force -Path $signed|Out-Null
$keytool=Join-Path (Split-Path ([string]$c.JavaExe) -Parent) 'keytool.exe'
if(!(Test-Path $keytool)){throw '未找到与验收基线一致的 JDK 21 keytool。'}
$expected=([string]$c.ReleaseCertificateSha256).Replace(':','').ToUpperInvariant()
if($expected -notmatch '^[A-F0-9]{64}$'){throw '配置中的发行证书 SHA-256 无效。'}
$names=@('phone','tablet')
foreach($device in $names){
  $name="PrivateDocs-0.1.1-$device-arm64-release-unsigned.app"
  $input=Join-Path $unsigned $name
  if(!(Test-Path -LiteralPath $input -PathType Leaf)){throw "缺少 $name"}
  $out=Join-Path $signed ("PrivateDocs-0.1.1-$device-arm64-release-signed.app")
  if(Test-Path -LiteralPath $out){throw "拒绝覆盖已有签名包：$out"}
  Write-Host "即将使用华为本机交互密码提示签署 $device 包；不要在终端命令中输入密码。"
  & $c.JavaExe '-Duser.language=en' '-jar' $c.SigningToolJar 'sign-app' '-mode' 'localSign' '-keyAlias' $c.ReleaseKeyAlias '-keystoreFile' $c.ReleaseKeystore '-appCertFile' $c.ReleaseCertificate '-profileFile' $c.ReleaseProfile '-profileSigned' '1' '-inFile' $input '-inForm' 'zip' '-outFile' $out '-signAlg' 'SHA256withECDSA' '-compatibleVersion' '14' '-signCode' '1' '-pwdInputMode' '1'
  if($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $out)){throw "华为签名失败：$device"}
  $check=Join-Path $signed (".$device-verify")
  New-Item -ItemType Directory -Force -Path $check|Out-Null
  $chain=Join-Path $check 'chain.cer'; $profile=Join-Path $check 'profile.p7b'
  & $c.JavaExe '-Duser.language=en' '-jar' $c.SigningToolJar 'verify-app' '-inFile' $out '-inForm' 'zip' '-outCertChain' $chain '-outProfile' $profile
  if($LASTEXITCODE -ne 0){throw "Huawei verify-app 未通过：$device"}
  $certInfo=& $keytool '-printcert' '-file' $chain 2>$null | Out-String
  $normal=($certInfo -replace '[^A-Fa-f0-9:]','')
  $fingerprints=[regex]::Matches($certInfo,'SHA256:\s*([A-Fa-f0-9:]{95})') | ForEach-Object { $_.Groups[1].Value.Replace(':','').ToUpperInvariant() }
  if($expected -notin $fingerprints){throw "签名证书链未包含配置的 Wanning Release 指纹：$device"}
  if((Get-FileHash $profile -Algorithm SHA256).Hash -ne (Get-FileHash $c.ReleaseProfile -Algorithm SHA256).Hash){throw "包内发布 Profile 与批准输入不一致：$device"}
  & python (Join-Path $repo 'scripts\check_harmony_release_app.py') $out --device $device --version 0.1.1 --version-code 2
  if($LASTEXITCODE -ne 0){throw "发行包结构读回检查失败：$device"}
  Remove-Item -LiteralPath $check -Recurse -Force
}
$manifest=Join-Path $signed 'SIGNED-SHA256SUMS.txt'
if(Test-Path $manifest){throw '签名哈希清单已存在，拒绝覆盖。'}
Get-ChildItem -LiteralPath $signed -File -Filter 'PrivateDocs-0.1.1-*-arm64-release-signed.app' | Get-FileHash -Algorithm SHA256 | ForEach-Object { '{0}  {1}' -f $_.Hash.ToLowerInvariant(),$_.Path | Add-Content -LiteralPath $manifest -Encoding ascii }
$report=Join-Path $signed 'SIGNING-ACCEPTANCE.md'
if(Test-Path $report){throw '签名验收记录已存在，拒绝覆盖。'}
$lines=@('# WN-003 HarmonyOS 0.1.1 / 2 · 本机发行签名验收','','- Bundle Name: `online.anwaning.privatedocs.native`','- APP ID: `6917624484363315056`','- Release key alias: `'+$c.ReleaseKeyAlias+'`','- Leaf certificate SHA-256: `'+$expected+'`','- Huawei `verify-app`: passed for phone and tablet.','- Embedded Profile matched the configured Release Profile for both App Packs.','- Static App Pack/HAP read-back: version, device type, Release mode, zero `requestPermissions`, ArkTS bytecode, arm64-v8a libraries and ZIP CRC passed.','- Signed package SHA-256:','')
foreach($f in Get-ChildItem -LiteralPath $signed -File -Filter 'PrivateDocs-0.1.1-*-arm64-release-signed.app'){$hash=(Get-FileHash $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant();$lines+="  - ``$($f.Name)`` · $($f.Length) bytes · ``$hash``"}
$lines+=@('','Device installation and owner acceptance are not inferred from this signing report. AppGallery Connect review/publishing is not performed by this script.')
$lines|Set-Content -LiteralPath $report -Encoding utf8
Write-Host "正式发行签名和读回验收完成；清单：$manifest"
