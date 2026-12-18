#requires -Version 7.0
param([string]$ConfigPath = (Join-Path $PSScriptRoot 'config.local.json'))
$ErrorActionPreference='Stop'; Set-StrictMode -Version Latest
$c=Get-Content -LiteralPath $ConfigPath -Raw -Encoding utf8 | ConvertFrom-Json
if($c.RunId -notmatch '^C7-[A-Za-z0-9-]{4,48}$' -or $c.RemoteRunRoot -ne '/opt/wanning/wn003-harmony-c7/runs'){throw '远端目录不符合项目白名单。'}
$sshBin=if($c.PSObject.Properties['GitForWindowsOpenSshBin'] -and $c.GitForWindowsOpenSshBin){[string]$c.GitForWindowsOpenSshBin}else{'C:\Program Files\Git\usr\bin'}
$ssh=Join-Path $sshBin 'ssh.exe';$sftp=Join-Path $sshBin 'sftp.exe';$keygen=Join-Path $sshBin 'ssh-keygen.exe';$scp=Join-Path $sshBin 'scp.exe'
foreach($tool in @($ssh,$sftp,$keygen,$scp)){if(!(Test-Path -LiteralPath $tool -PathType Leaf)){throw "缺少固定 Git for Windows OpenSSH 工具：$tool"}}
$null=& $ssh -V 2>&1
$tempRoot=Join-Path $env:TEMP $c.RunId;$hostFile=Join-Path $tempRoot 'known_hosts'
if(!(Test-Path -LiteralPath $hostFile -PathType Leaf)){throw '缺少 01 云端准备阶段固定的 known_hosts；拒绝重新扫描并信任主机。'}
$actualFp=(& $keygen -lf $hostFile -E sha256 | ForEach-Object{if($_ -match '(SHA256:[A-Za-z0-9+/=]+)'){$Matches[1]}} | Select-Object -First 1)
if($actualFp -ne [string]$c.HostKeyFingerprint){throw '现有 known_hosts 主机指纹不符；拒绝连接。'}
$opts=@('-i',[string]$c.SshKeyPath,'-P',[string]$c.ServerPort,'-o','BatchMode=yes','-o','IdentitiesOnly=yes','-o','StrictHostKeyChecking=yes','-o',"UserKnownHostsFile=$hostFile",'-o','ConnectTimeout=10','-o','ServerAliveInterval=15','-o','ServerAliveCountMax=4')
$sshOpts=@('-i',[string]$c.SshKeyPath,'-p',[string]$c.ServerPort,'-o','BatchMode=yes','-o','IdentitiesOnly=yes','-o','StrictHostKeyChecking=yes','-o',"UserKnownHostsFile=$hostFile",'-o','ConnectTimeout=10','-o','ServerAliveInterval=15','-o','ServerAliveCountMax=4')
$target="$($c.SshUser)@$($c.ServerAddress)";$runRoot="$($c.RemoteRunRoot)/$($c.RunId)";$remote="$runRoot/output";$dest=[string]$c.LocalUnsignedDirectory
New-Item -ItemType Directory -Force -Path $dest | Out-Null
$sums=& $ssh @sshOpts $target "cat '$remote/SHA256SUMS.txt'"
if($LASTEXITCODE -ne 0 -or !$sums){throw '读取远端 SHA256SUMS 失败。'}
$sumMap=@{};foreach($line in $sums){if($line -match '^([a-f0-9]{64})\s+\*?(.+)$'){$name=[IO.Path]::GetFileName($Matches[2]);$hash=$Matches[1];if($sumMap.ContainsKey($name) -and $sumMap[$name] -ne $hash){throw "远端清单重复项冲突：$name"};$sumMap[$name]=$hash}else{throw "远端 SHA 清单格式错误：$line"}}
$items=@('PrivateDocs-0.1.1-phone-arm64-release-unsigned.app','PrivateDocs-0.1.1-tablet-arm64-release-unsigned.app','BUILD-METADATA.txt','build.log','build.exit','hvigor-version.txt')
$stage=Join-Path $tempRoot 'download';New-Item -ItemType Directory -Force -Path $stage|Out-Null
Push-Location $stage
try{
  foreach($name in $items){
    if(!$sumMap.ContainsKey($name)){throw "远端清单缺少 $name"}
    $expected=$sumMap[$name];$final=Join-Path $dest $name;$partial="$name.partial"
    if(Test-Path -LiteralPath $final){$actual=(Get-FileHash -LiteralPath $final -Algorithm SHA256).Hash.ToLowerInvariant();if($actual -ne $expected){throw "现有文件 SHA 不同，拒绝覆盖：$final"};Write-Host "已存在且匹配：$name";continue}
    if(Test-Path -LiteralPath $partial){$remoteSize=(& $ssh @sshOpts $target "stat -c %s '$runRoot/logs/$name'");if($name -in @('PrivateDocs-0.1.1-phone-arm64-release-unsigned.app','PrivateDocs-0.1.1-tablet-arm64-release-unsigned.app','BUILD-METADATA.txt')){$remoteSize=(& $ssh @sshOpts $target "stat -c %s '$remote/$name'")};if($LASTEXITCODE -ne 0 -or [long](Get-Item -LiteralPath $partial).Length -gt [long]$remoteSize){throw "本地 partial 超过远端文件大小或无法核对，保留现场：$name"};if([long](Get-Item -LiteralPath $partial).Length -eq [long]$remoteSize){$ph=(Get-FileHash -LiteralPath $partial -Algorithm SHA256).Hash.ToLowerInvariant();if($ph -ne $expected){throw "完整 partial 的 SHA 不一致，保留现场：$name"};Move-Item -LiteralPath $partial -Destination $final;continue}}
    $remoteFile=if($name -in @('build.log','build.exit','hvigor-version.txt')){"$runRoot/logs/$name"}else{"$remote/$name"}
    $sftpBatch=Join-Path $tempRoot 'sftp-resume.txt';@("get -a `"$remoteFile`" `"$partial`"",'quit')|Set-Content -LiteralPath $sftpBatch -Encoding ascii
    & $sftp -b $sftpBatch @opts $target
    if($LASTEXITCODE -ne 0){throw "SFTP 续传失败；保留 $partial，使用相同 RunId 重试：$name"}
    $actual=(Get-FileHash -LiteralPath $partial -Algorithm SHA256).Hash.ToLowerInvariant()
    if($actual -ne $expected){throw "回传 SHA 不一致；保留 $partial：$name"}
    Move-Item -LiteralPath $partial -Destination $final;Write-Host "回传并核验：$name"
  }
}finally{Pop-Location}
$manifest=Join-Path $dest 'REMOTE-SHA256SUMS.txt';$manifestText=($sums -join "`n")+"`n"
if(Test-Path -LiteralPath $manifest){if((Get-Content -LiteralPath $manifest -Raw -Encoding utf8) -ne $manifestText){throw '远端清单与已有副本不同，拒绝覆盖。'}}else{$manifestText|Set-Content -LiteralPath $manifest -Encoding ascii}
Write-Host "回传与逐项 SHA-256 校验完成：$dest"
Write-Host '网络中断可用同一 RunId 重跑；get -a 续传相对路径 partial。SHA 不一致时不会覆盖或删除 partial。'
