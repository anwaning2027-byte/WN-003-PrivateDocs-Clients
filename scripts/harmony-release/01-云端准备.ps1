#requires -Version 7.0
param([string]$ConfigPath=(Join-Path $PSScriptRoot 'config.local.json'))
$ErrorActionPreference='Stop';Set-StrictMode -Version Latest
function Stop-Here([string]$Message){throw $Message}
$c=Get-Content -LiteralPath $ConfigPath -Raw -Encoding utf8|ConvertFrom-Json
function Get-ConfigValue([string]$Name,$Default=$null){$property=$c.PSObject.Properties[$Name];if($null -ne $property -and $null -ne $property.Value -and [string]$property.Value -ne ''){return $property.Value};return $Default}
$repo=(Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$gitExe=[string](Get-ConfigValue 'GitExe' 'C:\Program Files\Git\cmd\git.exe')
$tarExe=[string](Get-ConfigValue 'WindowsTarExe' (Join-Path $env:SystemRoot 'System32\tar.exe'))
$sshBin=[string](Get-ConfigValue 'GitForWindowsOpenSshBin' 'C:\Program Files\Git\usr\bin')
$ssh=Join-Path $sshBin 'ssh.exe';$scp=Join-Path $sshBin 'scp.exe';$keyscan=Join-Path $sshBin 'ssh-keyscan.exe';$keygen=Join-Path $sshBin 'ssh-keygen.exe'
foreach($tool in @($gitExe,$tarExe,$ssh,$scp,$keyscan,$keygen)){if(!(Test-Path -LiteralPath $tool -PathType Leaf)){Stop-Here "缺少已指定的工具：$tool"}}
if($PSVersionTable.PSVersion.Major -lt 7){Stop-Here '必须使用 PowerShell 7；请从 pwsh 启动。'}
$gitVersion=(& $gitExe --version|Out-String).Trim();$tarVersion=(& $tarExe --version|Select-Object -First 1)
Write-Host "Git：$gitVersion；Windows 原生 tar：$tarVersion"
$runId=[string]$c.RunId
if($c.ServerAddress -notmatch '^([0-9]{1,3}\.){3}[0-9]{1,3}$' -and $c.ServerAddress -notmatch '^[A-Za-z0-9.-]+$'){Stop-Here '请在本地配置中填写服务器地址。'}
if([string]$c.HostKeyFingerprint -notmatch '^SHA256:[A-Za-z0-9+/]{20,}={0,2}$'){Stop-Here '请先从云控制台取得并固定 SSH 主机指纹。'}
if($runId -notmatch '^C8-[A-Za-z0-9-]{4,48}$' -or $c.RemoteRunRoot -cne '/opt/wanning/wn003-harmony-c8/runs'){Stop-Here 'RunId 或远端根目录超出项目白名单。'}
$status=& $gitExe -C $repo status --porcelain=v1;if($LASTEXITCODE -ne 0 -or $status){Stop-Here '请先提交并同步源码，拒绝打包未提交变更。'}
$commit=(& $gitExe -C $repo rev-parse HEAD).Trim();$expectedSource=Get-ConfigValue 'ExpectedSourceCommit';if(!$expectedSource -or $expectedSource -ne $commit){Stop-Here '当前源码提交与配置固定提交不一致。'}
$link=(& $gitExe -C $repo ls-tree $commit 'third_party/privatedocs-core');if($LASTEXITCODE -ne 0 -or $link -notmatch '^160000 commit ([0-9a-f]{40})'){Stop-Here '父仓库没有锁定 Rust 内核子模块提交。'}
$coreCommit=$Matches[1];$coreDir=Join-Path $repo 'third_party\privatedocs-core';$actualCore=(& $gitExe -C $coreDir rev-parse HEAD).Trim();if($actualCore -ne $coreCommit){Stop-Here 'Rust 子模块工作区与父仓库 gitlink 不一致。'}
$expectedCore=Get-ConfigValue 'ExpectedCoreCommit';if(!$expectedCore -or $coreCommit -ne [string]$expectedCore){Stop-Here 'Rust 子模块提交与冻结 C8 基线不一致。'}
$core=[string]$c.CoreArchivePath;if(!(Test-Path -LiteralPath $core -PathType Leaf)){Stop-Here 'Rust OHOS 静态库不存在。'}
$coreHash=(Get-FileHash -LiteralPath $core -Algorithm SHA256).Hash.ToLowerInvariant();if($coreHash -ne ([string]$c.CoreArchiveSha256).ToLowerInvariant()){Stop-Here 'Rust OHOS 静态库 SHA-256 不一致。'}
$key=[string]$c.SshKeyPath;if(!(Test-Path -LiteralPath $key -PathType Leaf)){Stop-Here 'SSH 私钥不存在。'}
$sshVersion=(& $ssh -V 2>&1|Out-String).Trim();Write-Host "固定使用：$sshVersion"
$tempRoot=Join-Path $c.LocalProvenanceDirectory 'inputs';if(Test-Path -LiteralPath $tempRoot){Stop-Here "RunId 的临时目录已存在；保留现场。请核对后使用新 RunId 重试：$tempRoot"}
$knownHosts=Join-Path $tempRoot 'known_hosts'
# 先在临时文件核对云控制台指纹；只在匹配后写入固定 known_hosts。
$candidate=Join-Path $env:TEMP ($runId+'-known-hosts-candidate')
& $keyscan -T 10 -p ([int]$c.ServerPort) -t ed25519 ([string]$c.ServerAddress) 2>$null|Set-Content -LiteralPath $candidate -Encoding ascii
if(!(Test-Path -LiteralPath $candidate) -or (Get-Item $candidate).Length -eq 0){Stop-Here '无法读取 SSH 主机公钥。'}
$actual=(& $keygen -lf $candidate -E sha256|ForEach-Object{if($_ -match '(SHA256:[A-Za-z0-9+/=]+)'){$Matches[1]}}|Select-Object -First 1)
if($actual -cne [string]$c.HostKeyFingerprint){Stop-Here 'SSH 指纹与云控制台固定值不匹配；未连接。'}
New-Item -ItemType Directory -Force -Path $tempRoot|Out-Null;Move-Item -LiteralPath $candidate -Destination $knownHosts
$sshArgs=@('-i',$key,'-p',[string]$c.ServerPort,'-o','BatchMode=yes','-o','IdentitiesOnly=yes','-o','StrictHostKeyChecking=yes','-o',"UserKnownHostsFile=$knownHosts",'-o','ConnectTimeout=10','-o','ServerAliveInterval=15','-o','ServerAliveCountMax=4')
$scpArgs=@('-O','-i',$key,'-P',[string]$c.ServerPort,'-o','BatchMode=yes','-o','IdentitiesOnly=yes','-o','StrictHostKeyChecking=yes','-o',"UserKnownHostsFile=$knownHosts",'-o','ConnectTimeout=10','-o','ServerAliveInterval=15','-o','ServerAliveCountMax=4')
$target="$($c.SshUser)@$($c.ServerAddress)";$remote="$($c.RemoteRunRoot)/$runId"
& $ssh @sshArgs $target "test ! -e '$remote' && uname -sm && free -h && df -h / && '$($c.JavaHome)/bin/java' -version && command -v unzip && ldconfig -p | grep -q 'libGL.so.1'"
if($LASTEXITCODE -ne 0){Stop-Here '远端路径已存在或 Linux/JDK/unzip/libGL 预检失败；未创建运行目录。'}
New-Item -ItemType Directory -Path (Join-Path $tempRoot 'source')|Out-Null
$sourceTar=Join-Path $tempRoot 'source.tar';$abiTar=Join-Path $tempRoot 'core-abi-include.tar'
& $gitExe -C $repo archive --format=tar --output=$sourceTar $commit -- LICENSE apps/harmonyos shared/bridge shared/runtime shared/design scripts/sync_design.py scripts/check_core_archives.py scripts/check_harmony_release_app.py scripts/harmony-release/build-harmony.sh apps/ios/PrivateDocs/Design.swift apps/android/app/src/main/java/online/anwaning/privatedocs/Design.kt prototypes/ui1/site/assets/icons prototypes/ui1/site/assets/brand.png prototypes/ui1/site/assets/document.png prototypes/ui1/site/assets/employment.png prototypes/ui1/site/assets/rental.png prototypes/ui1/site/assets/chat.png prototypes/ui1/site/licenses;if($LASTEXITCODE -ne 0){Stop-Here 'git archive 源码失败。'}
& $tarExe -xf $sourceTar -C (Join-Path $tempRoot 'source');if($LASTEXITCODE -ne 0){Stop-Here 'Windows 原生 tar 解包失败。'}
$stage=Join-Path $tempRoot 'source';$coreDest=Join-Path $stage 'artifacts\ohos\arm64-v8a\libwanning_privatedocs.a';New-Item -ItemType Directory -Force -Path (Split-Path $coreDest)|Out-Null;Copy-Item -LiteralPath $core -Destination $coreDest
Push-Location $coreDir;try{& $gitExe archive --format=tar --prefix='third_party/privatedocs-core/' --output=$abiTar $coreCommit 'bindings/c-abi/include';if($LASTEXITCODE -ne 0){Stop-Here '锁定 Rust 子模块 C ABI 头文件归档失败。'}}finally{Pop-Location}
$coreTar=Join-Path $tempRoot 'core.tar'
& $gitExe -C $coreDir archive --format=tar --prefix='third_party/privatedocs-core/' --output=$coreTar $coreCommit
if($LASTEXITCODE){Stop-Here '完整子模块导出失败。'}
& $tarExe -xf $coreTar -C $stage;if($LASTEXITCODE -ne 0){Stop-Here 'ABI include 归档解包失败。'}
$header=Join-Path $stage 'third_party\privatedocs-core\bindings\c-abi\include\wanning_privatedocs.h';if(!(Test-Path -LiteralPath $header -PathType Leaf)){Stop-Here 'ABI include 归档未包含所需头文件。'}
$abiHash=(Get-FileHash $abiTar -Algorithm SHA256).Hash.ToLowerInvariant()
@("source_commit=$commit","core_commit=$coreCommit","core_sha256=$coreHash","core_include_sha256=$abiHash","release_version=0.1.2","version_code=3")|Set-Content -LiteralPath (Join-Path $stage 'C8-BUILD-INPUT.txt') -Encoding ascii
$archive=Join-Path $tempRoot 'source-with-core.tar.gz';Push-Location $stage;try{& $tarExe -czf $archive .;if($LASTEXITCODE -ne 0){Stop-Here 'Windows 原生 tar 打包失败。'}}finally{Pop-Location}
$sourceHash=(Get-FileHash $archive -Algorithm SHA256).Hash.ToLowerInvariant()
$abiHashFile=Join-Path $tempRoot 'core-abi-include.sha256';"$abiHash  core-abi-include.tar"|Set-Content -LiteralPath $abiHashFile -Encoding ascii
& $ssh @sshArgs $target "umask 077; mkdir -p '$($c.RemoteRunRoot)' && mkdir '$remote'"
if($LASTEXITCODE -ne 0){Stop-Here '无法创建项目专用远端运行目录。'}
$runner=Join-Path $stage 'scripts\harmony-release\build-harmony.sh'
foreach($item in @(@{path=$runner;name='build-harmony.sh';hash=(Get-FileHash $runner).Hash.ToLowerInvariant()},@{path=$archive;name='source-with-core.tar.gz';hash=$sourceHash},@{path=$abiTar;name='core-abi-include.tar';hash=$abiHash})){$part="$remote/$($item.name).partial";& $scp @scpArgs $item.path "${target}:$part";if($LASTEXITCODE -ne 0){Stop-Here "SCP 传输失败，保留远端 partial：$($item.name)"};$remoteHash=(& $ssh @sshArgs $target "sha256sum '$part' | cut -d ' ' -f1").Trim();if($LASTEXITCODE -ne 0 -or $remoteHash -ne $item.hash){Stop-Here "远端 SHA 不一致，保留 partial：$($item.name)"};& $ssh @sshArgs $target "test ! -e '$remote/$($item.name)' && mv -- '$part' '$remote/$($item.name)'";if($LASTEXITCODE -ne 0){Stop-Here "拒绝覆盖已存在远端输入：$($item.name)"}}
$archiveHashFile=Join-Path $tempRoot 'source-with-core.sha256';"$sourceHash  source-with-core.tar.gz"|Set-Content -LiteralPath $archiveHashFile -Encoding ascii
$launch=@"
#!/bin/bash
set -eu
export WN003_RUN_ROOT='$remote' HARMONY_CLT_HOME='$($c.HarmonyCliHome)' HARMONY_CLI_ARCHIVE='$($c.HarmonyCliArchive)'
export SOURCE_SHA256='$sourceHash' CORE_INCLUDE_SHA256='$abiHash' JAVA_HOME='$($c.JavaHome)'
cd '$remote'
exec bash ./build-harmony.sh
"@
$launch.Replace("`r","")|Set-Content (Join-Path $tempRoot 'launch.sh') -NoNewline -Encoding utf8NoBOM
& $scp @scpArgs (Join-Path $tempRoot 'launch.sh') "${target}:$remote/launch.sh"
if($LASTEXITCODE){Stop-Here '启动脚本上传失败'}
$launchHash=(Get-FileHash (Join-Path $tempRoot 'launch.sh')).Hash
& $ssh @sshArgs $target "cd '$remote' && echo '$launchHash  launch.sh' | sha256sum -c -"
if($LASTEXITCODE){Stop-Here '启动脚本回读失败'}
Write-Host "源码提交：$commit；Rust 子模块：$coreCommit"
Write-Host "源码归档 SHA-256：$sourceHash；ABI include SHA-256：$abiHash；Rust 静态库 SHA-256：$coreHash"
Write-Host "远端输入已逐文件复核：$remote。Windows tar 与 Git for Windows OpenSSH 版本/路径已固定。"
