param([string]$ConfigPath = (Join-Path $PSScriptRoot 'config.local.json'))
$ErrorActionPreference='Stop'; Set-StrictMode -Version Latest
$c=Get-Content -LiteralPath $ConfigPath -Raw|ConvertFrom-Json
if($c.RunId -notmatch '^C7-[A-Za-z0-9-]{4,48}$' -or $c.RemoteRunRoot -ne '/opt/wanning/wn003-harmony-c7/runs'){throw '远端目录不符合项目白名单。'}
$hostFile=Join-Path $env:TEMP ($c.RunId+'-known_hosts')
ssh-keyscan.exe -T 10 -p ([int]$c.ServerPort) -t ed25519 ([string]$c.ServerAddress) 2>$null|Set-Content -LiteralPath $hostFile -Encoding ascii
$fp=(& ssh-keygen.exe -lf $hostFile -E sha256|ForEach-Object{if($_ -match '(SHA256:[A-Za-z0-9+/=]+)'){$Matches[1]}}|Select-Object -First 1)
if($fp -ne [string]$c.HostKeyFingerprint){throw 'SSH 主机指纹不匹配。'}
$opts=@('-i',[string]$c.SshKeyPath,'-P',[string]$c.ServerPort,'-o','BatchMode=yes','-o','StrictHostKeyChecking=yes','-o',"UserKnownHostsFile=$hostFile")
$target="$($c.SshUser)@$($c.ServerAddress)"; $runRoot="$($c.RemoteRunRoot)/$($c.RunId)"; $remote="$runRoot/output"; $dest=[string]$c.LocalUnsignedDirectory
New-Item -ItemType Directory -Force -Path $dest|Out-Null
$sums=(& ssh.exe -i $c.SshKeyPath -p $c.ServerPort -o BatchMode=yes -o StrictHostKeyChecking=yes -o "UserKnownHostsFile=$hostFile" $target "cat '$remote/SHA256SUMS.txt'")
if($LASTEXITCODE -ne 0 -or !$sums){throw '读取远端 SHA256SUMS 失败。'}
$sumMap=@{}; foreach($line in $sums){if($line -match '^([a-f0-9]{64})\s+\*?(.+)$'){$sumMap[$Matches[2]]=$Matches[1]}else{throw "SHA 清单格式错误：$line"}}
foreach($name in @('PrivateDocs-0.1.1-phone-arm64-release-unsigned.app','PrivateDocs-0.1.1-tablet-arm64-release-unsigned.app','BUILD-METADATA.txt','build.log','build.exit','hvigor-version.txt')){
  if(!$sumMap.ContainsKey($name)){throw "清单缺少 $name"}
  $expected=$sumMap[$name]; $final=Join-Path $dest $name
  if(Test-Path -LiteralPath $final){$actual=(Get-FileHash -LiteralPath $final -Algorithm SHA256).Hash.ToLowerInvariant();if($actual -ne $expected){throw "现有文件哈希不同，拒绝覆盖：$final"};Write-Host "已存在且匹配：$name";continue}
  $partial="$final.partial"; $batch=Join-Path $env:TEMP ($c.RunId+'-sftp.txt')
  $remoteFile=if($name -in @('build.log','build.exit','hvigor-version.txt')){"$runRoot/logs/$name"}else{"$remote/$name"}
  @("get -a `"$remoteFile`" `"$partial`"",'quit')|Set-Content -LiteralPath $batch -Encoding ascii
  & sftp.exe -b $batch @opts $target
  if($LASTEXITCODE -ne 0){throw "SFTP 回传失败，可重试续传：$name"}
  $actual=(Get-FileHash -LiteralPath $partial -Algorithm SHA256).Hash.ToLowerInvariant()
  if($actual -ne $expected){throw "回传哈希不一致，保留 .partial 供诊断：$name"}
  Move-Item -LiteralPath $partial -Destination $final
}
$manifest=Join-Path $dest 'REMOTE-SHA256SUMS.txt'; if(Test-Path $manifest){if((Get-Content $manifest -Raw) -ne (($sums -join "`n")+"`n")){throw '本地远端清单与已有清单不同，拒绝覆盖。'}}else{$sums|Set-Content -LiteralPath $manifest -Encoding ascii}
Write-Host "回传和 SHA-256 校验完成：$dest"
