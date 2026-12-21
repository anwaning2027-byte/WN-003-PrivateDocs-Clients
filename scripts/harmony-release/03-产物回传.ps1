#requires -Version 7.0
param([string]$ConfigPath = (Join-Path $PSScriptRoot 'config.local.json'))
$ErrorActionPreference='Stop'; Set-StrictMode -Version Latest
$c=Get-Content -LiteralPath $ConfigPath -Raw -Encoding utf8 | ConvertFrom-Json
if($c.RunId -notmatch '^C8-[A-Za-z0-9-]{4,48}$' -or $c.RemoteRunRoot -ne '/opt/wanning/wn003-harmony-c8/runs'){throw '远端目录不符合项目白名单。'}
$sshBin=if($c.PSObject.Properties['GitForWindowsOpenSshBin'] -and $c.GitForWindowsOpenSshBin){[string]$c.GitForWindowsOpenSshBin}else{'C:\Program Files\Git\usr\bin'}
$ssh=Join-Path $sshBin 'ssh.exe';$sftp=Join-Path $sshBin 'sftp.exe';$keygen=Join-Path $sshBin 'ssh-keygen.exe';$scp=Join-Path $sshBin 'scp.exe'
foreach($tool in @($ssh,$sftp,$keygen,$scp)){if(!(Test-Path -LiteralPath $tool -PathType Leaf)){throw "缺少固定 Git for Windows OpenSSH 工具：$tool"}}
$null=& $ssh -V 2>&1
$tempRoot=Join-Path $c.LocalProvenanceDirectory "inputs";$hostFile=Join-Path $tempRoot 'known_hosts'
if(!(Test-Path -LiteralPath $hostFile -PathType Leaf)){throw '缺少 01 云端准备阶段固定的 known_hosts；拒绝重新扫描并信任主机。'}
$actualFp=(& $keygen -lf $hostFile -E sha256 | ForEach-Object{if($_ -match '(SHA256:[A-Za-z0-9+/=]+)'){$Matches[1]}} | Select-Object -First 1)
if($actualFp -cne [string]$c.HostKeyFingerprint){throw '现有 known_hosts 主机指纹不符；拒绝连接。'}
$opts=@('-i',[string]$c.SshKeyPath,'-P',[string]$c.ServerPort,'-o','BatchMode=yes','-o','IdentitiesOnly=yes','-o','StrictHostKeyChecking=yes','-o',"UserKnownHostsFile=$hostFile",'-o','ConnectTimeout=10','-o','ServerAliveInterval=15','-o','ServerAliveCountMax=4')
$sshOpts=@('-i',[string]$c.SshKeyPath,'-p',[string]$c.ServerPort,'-o','BatchMode=yes','-o','IdentitiesOnly=yes','-o','StrictHostKeyChecking=yes','-o',"UserKnownHostsFile=$hostFile",'-o','ConnectTimeout=10','-o','ServerAliveInterval=15','-o','ServerAliveCountMax=4')
$target="$($c.SshUser)@$($c.ServerAddress)";$runRoot="$($c.RemoteRunRoot)/$($c.RunId)";$remote="$runRoot/output";$dest=[string]$c.LocalUnsignedDirectory
New-Item -ItemType Directory -Force -Path $dest | Out-Null
$sums=& $ssh @sshOpts $target "cat '$remote/SHA256SUMS.txt'"
if($LASTEXITCODE -ne 0 -or !$sums){throw '读取远端 SHA256SUMS 失败。'}
$items=@('output/PrivateDocs-0.1.2-phone-arm64-release-unsigned.app','output/PrivateDocs-0.1.2-tablet-arm64-release-unsigned.app','output/BUILD-METADATA.txt','logs/build.log','logs/build.exit','logs/hvigor-version.txt','source-with-core.tar.gz','core-abi-include.tar','build-harmony.sh','launch.sh')
$sumMap=@{}
foreach($line in $sums){
  if($line -cnotmatch '^([a-f0-9]{64})  (.+)$' -or $Matches[2] -cnotin $items -or $sumMap.ContainsKey($Matches[2])){throw '校验清单存在异常项'}
  $sumMap[$Matches[2]]=$Matches[1]
}
if($sumMap.Count -ne $items.Count){throw '校验清单不完整'}
foreach($path in $items){
  $name=[IO.Path]::GetFileName($path)
  $expected=$sumMap[$path]
  if(!$path.Contains('/')){
    $localInput=if($name -eq 'build-harmony.sh'){Join-Path $tempRoot 'source/scripts/harmony-release/build-harmony.sh'}else{Join-Path $tempRoot $name}
    if((Get-FileHash -LiteralPath $localInput).Hash -ne $expected){throw "原始构建输入不一致：$name"}
    Write-Host "已回读本机原始输入并与云端匹配：$name"
    continue
  }
  $final=Join-Path $dest $name
  if(Test-Path -LiteralPath $final){
    if((Get-FileHash -LiteralPath $final).Hash -ne $expected){throw "已有文件不符：$name"}
    continue
  }
  $size=& $ssh @sshOpts $target "stat -c %s '$runRoot/$path'"
  if($LASTEXITCODE -or [long]$size -lt 1){throw "远端文件异常：$name"}
  $partial="$final.partial"
  $batch=Join-Path $tempRoot 'sftp-resume.txt'
  "get -a `"$runRoot/$path`" `"$($partial.Replace('\','/'))`""|Set-Content $batch -Encoding ascii
  for($attempt=1;$attempt -le 3;$attempt++){
    if(Test-Path $partial){
      if((Get-Item $partial).Length -gt [long]$size){throw 'partial 超出实际长度'}
      if((Get-Item $partial).Length -eq [long]$size){break}
    }
    $info=[Diagnostics.ProcessStartInfo]::new($sftp)
    $info.UseShellExecute=$false
    foreach($arg in (@('-b',$batch)+$opts+@($target))){$info.ArgumentList.Add($arg)}
    $proc=[Diagnostics.Process]::Start($info)
    $end=[DateTime]::UtcNow.AddMinutes(4)
    while(!$proc.WaitForExit(2000)){
      if(Test-Path $partial){Write-Host "$name 第 $attempt 次 $((Get-Item $partial).Length)/$size 字节"}
      if([DateTime]::UtcNow -gt $end){$proc.Kill($true);$proc.WaitForExit();break}
    }
    if($proc.ExitCode -eq 0){break}
  }
  if((Get-FileHash $partial).Hash -ne $expected){throw "未通过 SHA-256，保留 partial：$name"}
  [IO.File]::Move($partial,$final)
  Write-Host "已回读 $name $expected"
}
if((Get-Content (Join-Path $dest 'build.exit') -Raw).Trim() -ne 'exit_code=0'){throw '构建失败'}
$meta=Get-Content (Join-Path $dest 'BUILD-METADATA.txt') -Raw | ConvertFrom-StringData
if($meta.source_commit -ne $c.ExpectedSourceCommit -or $meta.core_commit -ne $c.ExpectedCoreCommit -or $meta.source_sha256 -ne $sumMap['source-with-core.tar.gz'] -or $meta.cli_sha256 -ne $c.HarmonyCliSha256 -or $meta.core_sha256 -ne $c.CoreArchiveSha256){throw '构建溯源不匹配'}
$manifest=Join-Path $dest 'REMOTE-SHA256SUMS.txt'
$raw=($sums -join "`n")+"`n"
if(Test-Path $manifest){if((Get-Content $manifest -Raw) -cne $raw){throw '清单冲突'}}else{[IO.File]::WriteAllText($manifest,$raw)}
Write-Host "完整回传验收通过：$dest"
