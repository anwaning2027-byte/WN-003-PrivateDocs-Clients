param([string]$ConfigPath = (Join-Path $PSScriptRoot 'config.local.json'),[switch]$CleanupProjectTemporaryFiles)
$ErrorActionPreference='Stop'; Set-StrictMode -Version Latest
$c=Get-Content -LiteralPath $ConfigPath -Raw|ConvertFrom-Json
if($c.RunId -notmatch '^C7-[A-Za-z0-9-]{4,48}$' -or $c.RemoteRunRoot -ne '/opt/wanning/wn003-harmony-c7/runs'){throw '远端清理目录不符合项目白名单。'}
$artifacts=[string]$c.LocalUnsignedDirectory
foreach($n in @('PrivateDocs-0.1.1-phone-arm64-release-unsigned.app','PrivateDocs-0.1.1-tablet-arm64-release-unsigned.app','REMOTE-SHA256SUMS.txt','build.log','build.exit')){if(!(Test-Path (Join-Path $artifacts $n))){throw "未完整回传，缺少 $n；保留云端数据。"}}
$map=@{}; foreach($line in Get-Content (Join-Path $artifacts 'REMOTE-SHA256SUMS.txt')){if($line -match '^([a-f0-9]{64})\s+\*?(.+)$'){$map[$Matches[2]]=$Matches[1]}else{throw '本地 SHA256SUMS 格式错误。'}}
foreach($n in @('PrivateDocs-0.1.1-phone-arm64-release-unsigned.app','PrivateDocs-0.1.1-tablet-arm64-release-unsigned.app','BUILD-METADATA.txt','build.log','build.exit','hvigor-version.txt')){if(!$map.ContainsKey($n)){throw "清单缺少 $n；保留云端数据。"};$local=Join-Path $artifacts $n;if((Get-FileHash $local -Algorithm SHA256).Hash.ToLowerInvariant() -ne $map[$n]){throw "本地回读文件哈希不符，保留云端数据：$n"}}
$hostFile=Join-Path $env:TEMP ($c.RunId+'-known_hosts'); ssh-keyscan.exe -T 10 -p $c.ServerPort -t ed25519 $c.ServerAddress 2>$null|Set-Content $hostFile -Encoding ascii
$fp=(& ssh-keygen.exe -lf $hostFile -E sha256|ForEach-Object{if($_ -match '(SHA256:[A-Za-z0-9+/=]+)'){$Matches[1]}}|Select-Object -First 1)
if($fp -ne [string]$c.HostKeyFingerprint){throw 'SSH 主机指纹不匹配；不连接服务器。'}
$target="$($c.SshUser)@$($c.ServerAddress)"; $path="$($c.RemoteRunRoot)/$($c.RunId)"
$active=& ssh.exe -i $c.SshKeyPath -p $c.ServerPort -o BatchMode=yes -o StrictHostKeyChecking=yes -o "UserKnownHostsFile=$hostFile" $target "pgrep -af '$($c.RunId)' || true"
if($active -match '02-云端构建|hvigor|ohpm|curl'){throw '仍检测到构建或下载进程，停止远端清理。'}
Write-Host "远端本次运行目录：$path"
if(!$CleanupProjectTemporaryFiles){Write-Host '仅完成状态预检，未删除远端文件。'
  Write-Host 'DigitalOcean 控制台：Droplet → Actions → Destroy。该不可逆操作必须由所有者在核对 IP 与 Droplet 名称后手动完成。'
  return
}
if($path -notmatch '^/opt/wanning/wn003-harmony-c7/runs/C7-[A-Za-z0-9-]{4,48}$'){throw '拒绝清理非本项目专属目录。'}
& ssh.exe -i $c.SshKeyPath -p $c.ServerPort -o BatchMode=yes -o StrictHostKeyChecking=yes -o "UserKnownHostsFile=$hostFile" $target "test -d '$path' && rm -rf -- '$path'"
if($LASTEXITCODE -ne 0){throw '远端项目临时目录清理失败。'}
Write-Host '只清理了本次 C7 运行目录；未删除共享 CLI/JDK/Rust 工具链，也未销毁云服务器。'
