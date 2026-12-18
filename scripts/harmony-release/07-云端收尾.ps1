#requires -Version 7.0
param([string]$ConfigPath = (Join-Path $PSScriptRoot 'config.local.json'),[switch]$CleanupProjectTemporaryFiles,[string]$ConfirmRunId='')
$ErrorActionPreference='Stop'; Set-StrictMode -Version Latest
$c=Get-Content -LiteralPath $ConfigPath -Raw|ConvertFrom-Json
if($c.RunId -notmatch '^C7-[A-Za-z0-9-]{4,48}$' -or $c.RemoteRunRoot -ne '/opt/wanning/wn003-harmony-c7/runs'){throw '远端清理目录不符合项目白名单。'}
$artifacts=[string]$c.LocalUnsignedDirectory
$manifest=Join-Path $artifacts 'REMOTE-SHA256SUMS.txt';if(!(Test-Path $manifest)){$manifest=Join-Path $artifacts 'SHA256SUMS.txt'}
foreach($n in @('PrivateDocs-0.1.1-phone-arm64-release-unsigned.app','PrivateDocs-0.1.1-tablet-arm64-release-unsigned.app','build.log','build.exit','BUILD-METADATA.txt','hvigor-version.txt')){if(!(Test-Path (Join-Path $artifacts $n))){throw "未完整回传，缺少 $n；保留云端数据。"}}
$map=@{}; foreach($line in Get-Content $manifest){if($line -match '^([a-f0-9]{64})\s+\*?(.+)$'){$name=[IO.Path]::GetFileName($Matches[2]);if($map.ContainsKey($name) -and $map[$name] -ne $Matches[1]){throw "SHA 清单重复项冲突：$name"};$map[$name]=$Matches[1]}else{throw '本地 SHA256SUMS 格式错误。'}}
foreach($n in @('PrivateDocs-0.1.1-phone-arm64-release-unsigned.app','PrivateDocs-0.1.1-tablet-arm64-release-unsigned.app','BUILD-METADATA.txt','build.log','build.exit','hvigor-version.txt')){if(!$map.ContainsKey($n)){throw "清单缺少 $n；保留云端数据。"};$local=Join-Path $artifacts $n;if((Get-FileHash $local -Algorithm SHA256).Hash.ToLowerInvariant() -ne $map[$n]){throw "本地回读文件哈希不符，保留云端数据：$n"}}
$hostFile=Join-Path (Join-Path $env:TEMP $c.RunId) 'known_hosts'
if(!(Test-Path -LiteralPath $hostFile -PathType Leaf)){throw '缺少 01 阶段固定的 known_hosts；拒绝重新扫描并信任主机。'}
$bin=if($c.PSObject.Properties['GitForWindowsOpenSshBin'] -and $c.GitForWindowsOpenSshBin){[string]$c.GitForWindowsOpenSshBin}else{'C:\Program Files\Git\usr\bin'}
$ssh=Join-Path $bin 'ssh.exe';$sshKeygen=Join-Path $bin 'ssh-keygen.exe'
if(!(Test-Path $ssh) -or !(Test-Path $sshKeygen)){throw '缺少固定 Git for Windows OpenSSH 工具。'}
$fp=(& $sshKeygen -lf $hostFile -E sha256|ForEach-Object{if($_ -match '(SHA256:[A-Za-z0-9+/=]+)'){$Matches[1]}}|Select-Object -First 1)
if($fp -ne [string]$c.HostKeyFingerprint){throw 'SSH 主机指纹不匹配；不连接服务器。'}
$target="$($c.SshUser)@$($c.ServerAddress)"; $path="$($c.RemoteRunRoot)/$($c.RunId)"
$sshArgs=@('-i',[string]$c.SshKeyPath,'-p',[string]$c.ServerPort,'-o','BatchMode=yes','-o','IdentitiesOnly=yes','-o','StrictHostKeyChecking=yes','-o',"UserKnownHostsFile=$hostFile",'-o','ConnectTimeout=10')
$active=& $ssh @sshArgs $target "ps -eo comm= | grep -E '^(java|hvigorw|ohpm|curl|unzip)$' || true"
if($active){throw "服务器仍有构建/下载工具运行（仅列进程名）：$($active -join ', ')；停止清理。"}
$prov=Join-Path (Join-Path (Split-Path (Split-Path $artifacts -Parent) -Parent) 'Provenance') 'C7-0.1.1-2'
$merged=Join-Path (Join-Path $prov 'final-input') 'source-with-core.tar.gz'
if(!(Test-Path -LiteralPath $merged)){Write-Host '溯源限制：本机尚无完整合并构建输入归档；保留云端 run 目录，不满足销毁前恢复门禁。'}
Write-Host "远端本次运行目录：$path"
if(!$CleanupProjectTemporaryFiles){Write-Host '仅完成状态预检，未删除远端文件。'
  Write-Host 'DigitalOcean 控制台：Droplet → Actions → Destroy。该不可逆操作必须由所有者在核对 IP 与 Droplet 名称后手动完成。'
  return
}
if($ConfirmRunId -cne [string]$c.RunId){throw '必须在明确获批后通过 -ConfirmRunId 输入本次完整 RunId；未删除任何服务器文件。'}
if(!(Test-Path -LiteralPath $merged)){throw '完整构建输入归档尚未本地持久恢复；拒绝删除远端 run 目录。'}
if($path -notmatch '^/opt/wanning/wn003-harmony-c7/runs/C7-[A-Za-z0-9-]{4,48}$'){throw '拒绝清理非本项目专属目录。'}
& $ssh @sshArgs $target "test -d '$path' && rm -rf -- '$path'"
if($LASTEXITCODE -ne 0){throw '远端项目临时目录清理失败。'}
Write-Host '只清理了本次 C7 运行目录；未删除共享 CLI/JDK/Rust 工具链，也未销毁云服务器。'
