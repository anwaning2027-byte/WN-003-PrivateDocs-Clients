#requires -Version 7.0
param([switch]$VerifyOnly)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root=Split-Path $PSScriptRoot -Parent
$runner=Join-Path $PSScriptRoot 'run.py'
& python -X utf8 -B $runner verify
if($LASTEXITCODE){throw '请先完整回传并核验'}
$c=Get-Content -LiteralPath (Join-Path $root 'CONFIG.json') -Raw|ConvertFrom-Json
foreach($k in 'JavaExe','SigningToolJar','ReleaseKeystore','ReleaseCertificate','ReleaseProfile'){
  $c.$k=[Environment]::ExpandEnvironmentVariables($c.$k)
}
$base=Join-Path $root "runs/$($c.RunId)"
$unsigned=Join-Path $base 'output'
$signed=Join-Path $base 'Signed'
foreach($p in @($c.JavaExe,$c.SigningToolJar,$c.ReleaseKeystore,$c.ReleaseCertificate,$c.ReleaseProfile)) { if(!(Test-Path -LiteralPath $p -PathType Leaf)){throw "签名所需文件缺失：$p"} }
New-Item -ItemType Directory -Force -Path $signed|Out-Null
$keytool=Join-Path (Split-Path ([string]$c.JavaExe) -Parent) 'keytool.exe'
if(!(Test-Path $keytool)){throw '未找到与验收基线一致的 JDK 21 keytool。'}
$expected=([string]$c.ReleaseCertificateSha256).Replace(':','').ToUpperInvariant()
if($expected -notmatch '^[A-F0-9]{64}$'){throw '配置中的发行证书 SHA-256 无效。'}
$meta=Get-Content (Join-Path $unsigned 'BUILD-METADATA.txt') -Raw|ConvertFrom-StringData
if($meta.source_commit -ne $c.ExpectedSourceCommit -or $meta.core_commit -ne $c.ExpectedCoreCommit -or $meta.version_code -ne 5 -or $meta.release_version -ne '0.1.4'){throw '签名前版本门禁不匹配'}
if($expected -ne '3bf162212c8e9a92d780b96009f30f9313ee3fc3609ec3148534162671850cd4' -or $c.ReleaseKeyAlias -cne 'Wanning-HarmonyOS-Release'){throw '非已批准的正式身份'}
$certInfo=& $keytool '-J-Duser.language=en' '-printcert' '-file' $c.ReleaseCertificate 2>$null | Out-String
if($LASTEXITCODE -or !(($certInfo -replace ':','').ToUpperInvariant().Contains($expected))){throw '正式证书指纹不符'}
$names=@('universal')
foreach($device in $names){
  $name="PrivateDocs-0.1.4-$device-arm64-release-unsigned.app"
  $sourceFile=Join-Path $unsigned $name
  if(!(Test-Path -LiteralPath $sourceFile -PathType Leaf)){throw "缺少 $name"}
  $out=Join-Path $signed ("PrivateDocs-0.1.4-$device-arm64-release-signed.app")
  $attempt=Join-Path $signed ("."+$device+"-"+[guid]::NewGuid().ToString('N')+".app")
  $already=Test-Path -LiteralPath $out
  if(!$already){
  if($VerifyOnly){throw "缺少正式签名包 $out"}
  Write-Host "只在华为工具的隐藏提示中输入口令。"
  & $c.JavaExe '-Duser.language=en' '-jar' $c.SigningToolJar 'sign-app' '-mode' 'localSign' '-keyAlias' $c.ReleaseKeyAlias '-keystoreFile' $c.ReleaseKeystore '-appCertFile' $c.ReleaseCertificate '-profileFile' $c.ReleaseProfile '-profileSigned' '1' '-inFile' $sourceFile '-inForm' 'zip' '-outFile' $attempt '-signAlg' 'SHA256withECDSA' '-compatibleVersion' '14' '-signCode' '1' '-pwdInputMode' '1'
  if($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $attempt)){throw "华为签名失败：$device"}
  }else{ $attempt=$out }
  $check=Join-Path (Join-Path $base 'LocalVerify') ("verify-"+$device+"-"+[guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Force -Path $check|Out-Null
  $chain=Join-Path $check 'chain.cer'; $profile=Join-Path $check 'profile.p7b'
  & $c.JavaExe '-Duser.language=en' '-jar' $c.SigningToolJar 'verify-app' '-inFile' $attempt '-inForm' 'zip' '-outCertChain' $chain '-outProfile' $profile
  if($LASTEXITCODE -ne 0){throw "Huawei verify-app 未通过：$device"}
  $certInfo=& $keytool '-J-Duser.language=en' '-printcert' '-file' $chain 2>$null | Out-String
  if($LASTEXITCODE){throw "证书检查失败"}
  $fingerprints=[regex]::Matches($certInfo,'SHA256:\s*([A-Fa-f0-9:]{95})') | ForEach-Object { $_.Groups[1].Value.Replace(':','').ToUpperInvariant() }
  if($expected -notin $fingerprints){throw "签名证书链未包含配置的 Wanning Release 指纹：$device"}
  if((Get-FileHash $profile -Algorithm SHA256).Hash -ne (Get-FileHash $c.ReleaseProfile -Algorithm SHA256).Hash){throw "包内发布 Profile 与批准输入不一致：$device"}
  & python -X utf8 -B $runner candidate $device $attempt
  if($LASTEXITCODE -ne 0){throw "发行包结构读回检查失败：$device"}
  if(!$already){[IO.File]::Move($attempt,$out)}
}
& python -X utf8 -B $runner signed
if($LASTEXITCODE){throw '签名后比对失败'}
$manifest=Join-Path $signed 'SIGNED-SHA256SUMS.txt'
$list=@(
Get-ChildItem -LiteralPath $signed -File -Filter 'PrivateDocs-0.1.4-universal-arm64-release-signed.app' | Get-FileHash -Algorithm SHA256 | ForEach-Object { '{0}  {1}' -f $_.Hash.ToLowerInvariant(),[IO.Path]::GetFileName($_.Path) })
if($list.Count -ne 1){throw '签名包数量异常'}
if($VerifyOnly -and !(Test-Path $manifest)){throw '缺少签名清单，请重新执行 04'}
if(Test-Path $manifest){if(Compare-Object (Get-Content $manifest) $list){throw '既有签名清单冲突'}}else{$list|Set-Content $manifest -Encoding ascii}
$report=Join-Path $signed 'SIGNING-ACCEPTANCE.md'
if(Test-Path $report){Write-Host '已复验已有签名包，保留旧记录。';return}
$lines=@('# WN-003 HarmonyOS 0.1.4 / 5 · 本机发行签名验收','','- Bundle Name: `online.anwaning.privatedocs.native`','- APP ID: `6917624484363315056`',"- Source: $($meta.source_commit)","- Release certificate SHA-256: $expected",'- Huawei `verify-app`: passed for one universal App Pack (phone + tablet declarations).','- Embedded Profile matched the configured Release Profile for the universal App Pack.','- Static App Pack/HAP read-back: version, device type, Release mode, zero `requestPermissions`, ArkTS bytecode, arm64-v8a libraries and ZIP CRC passed.','- Signed package SHA-256:','')
foreach($f in Get-ChildItem -LiteralPath $signed -File -Filter 'PrivateDocs-0.1.4-universal-arm64-release-signed.app'){$hash=(Get-FileHash $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant();$lines+="  - ``$($f.Name)`` · $($f.Length) bytes · ``$hash``"}
$lines+=@('','Device installation and owner acceptance are not inferred from this signing report. AppGallery Connect review/publishing is not performed by this script.')
$lines|Set-Content -LiteralPath $report -Encoding utf8
Write-Host "正式发行签名和读回验收完成；清单：$manifest"
