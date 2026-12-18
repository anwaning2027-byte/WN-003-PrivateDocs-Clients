param([string]$ConfigPath = (Join-Path $PSScriptRoot 'config.local.json'))
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
function Stop-Here([string]$Message) { throw $Message }
$config = Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$runId = [string]$config.RunId
if ($config.ServerAddress -notmatch '^([0-9]{1,3}\.){3}[0-9]{1,3}$' -and $config.ServerAddress -notmatch '^[A-Za-z0-9.-]+$') { Stop-Here '请在本地配置中填写服务器地址。' }
if ([string]$config.HostKeyFingerprint -notmatch '^SHA256:[A-Za-z0-9+/]{20,}={0,2}$') { Stop-Here '请先从云控制台取得并固定 SSH 主机指纹。' }
if ($runId -notmatch '^C7-[A-Za-z0-9-]{4,48}$') { Stop-Here 'RunId 只能包含 C7- 前缀、英文字母、数字和连字符。' }
if ([string]$config.RemoteRunRoot -notmatch '^/opt/wanning/wn003-harmony-c7/runs$') { Stop-Here '远端临时目录必须使用项目专用白名单路径。' }
$status = git -C $repo status --porcelain=v1
if ($LASTEXITCODE -ne 0 -or $status) { Stop-Here '请先提交并同步源码，确保工作区干净后再传输固定提交。' }
$commit = (git -C $repo rev-parse HEAD).Trim()
if ($config.ExpectedSourceCommit -and $config.ExpectedSourceCommit -ne $commit) { Stop-Here '当前源码提交与配置中的固定提交不一致。' }
$core = [string]$config.CoreArchivePath
if (!(Test-Path -LiteralPath $core -PathType Leaf)) { Stop-Here "未找到 Rust 静态库：$core" }
$coreHash = (Get-FileHash -LiteralPath $core -Algorithm SHA256).Hash.ToLowerInvariant()
if ($coreHash -ne ([string]$config.CoreArchiveSha256).ToLowerInvariant()) { Stop-Here 'Rust 静态库 SHA-256 不匹配。' }
$key = [string]$config.SshKeyPath
if (!(Test-Path -LiteralPath $key -PathType Leaf)) { Stop-Here "SSH 私钥不存在：$key" }
foreach ($tool in @('ssh.exe','scp.exe','ssh-keyscan.exe','ssh-keygen.exe','git.exe','tar.exe')) { if (!(Get-Command $tool -ErrorAction SilentlyContinue)) { Stop-Here "缺少 Windows OpenSSH/Git 工具：$tool" } }
$tempRoot = Join-Path $env:TEMP $runId
if (Test-Path -LiteralPath $tempRoot) { Stop-Here "临时目录已存在，避免覆盖：$tempRoot" }
New-Item -ItemType Directory -Path $tempRoot | Out-Null
$stage = Join-Path $tempRoot 'source'
New-Item -ItemType Directory -Path $stage | Out-Null
$gitTar = Join-Path $tempRoot 'source.tar'
git -C $repo archive --format=tar --output=$gitTar $commit
if ($LASTEXITCODE -ne 0) { Stop-Here 'git archive 失败。' }
tar.exe -xf $gitTar -C $stage
if ($LASTEXITCODE -ne 0) { Stop-Here '源码归档解包失败。' }
$coreDestination = Join-Path $stage 'artifacts\ohos\arm64-v8a\libwanning_privatedocs.a'
New-Item -ItemType Directory -Force -Path (Split-Path $coreDestination) | Out-Null
Copy-Item -LiteralPath $core -Destination $coreDestination
@("source_commit=$commit", "core_sha256=$coreHash", "release_version=0.1.1", "version_code=2") | Set-Content -LiteralPath (Join-Path $stage 'C7-BUILD-INPUT.txt') -Encoding ascii
$archive = Join-Path $tempRoot 'source-with-core.tar.gz'
tar.exe -czf $archive -C $stage .
if ($LASTEXITCODE -ne 0) { Stop-Here '源码和固定 Rust 静态库打包失败。' }
$knownHosts = Join-Path $tempRoot 'known_hosts'
ssh-keyscan.exe -T 10 -p ([int]$config.ServerPort) -t ed25519 ([string]$config.ServerAddress) 2>$null | Set-Content -LiteralPath $knownHosts -Encoding ascii
if (!(Test-Path -LiteralPath $knownHosts) -or (Get-Item $knownHosts).Length -eq 0) { Stop-Here '无法读取 SSH 主机公钥。' }
$actual = (& ssh-keygen.exe -lf $knownHosts -E sha256 | ForEach-Object { if ($_ -match '(SHA256:[A-Za-z0-9+/=]+)') { $Matches[1] } } | Select-Object -First 1)
if ($actual -ne [string]$config.HostKeyFingerprint) { Stop-Here 'SSH 主机指纹不匹配；未连接也未传输文件。' }
$sshBase = @('-i',$key,'-p',[string]$config.ServerPort,'-o','BatchMode=yes','-o','StrictHostKeyChecking=yes','-o',"UserKnownHostsFile=$knownHosts")
$target = "$($config.SshUser)@$($config.ServerAddress)"
$remote = "$($config.RemoteRunRoot)/$runId"
& ssh.exe @sshBase $target "mkdir -p '$remote' && uname -sm && free -h && df -h / && '$($config.JavaHome)/bin/java' -version"
if ($LASTEXITCODE -ne 0) { Stop-Here '服务器身份已核验，但环境预检未通过；未上传源码。' }
& scp.exe @sshBase $archive "$target`:$remote/source-with-core.tar.gz"
if ($LASTEXITCODE -ne 0) { Stop-Here '源码传输失败；可安全重跑，远端文件不会参与构建除非 SHA 校验通过。' }
$archiveHash = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash.ToLowerInvariant()
$remoteHash = (& ssh.exe @sshBase $target "sha256sum '$remote/source-with-core.tar.gz' | cut -d ' ' -f1").Trim()
if ($LASTEXITCODE -ne 0 -or $remoteHash -ne $archiveHash) { Stop-Here '远端归档回读 SHA-256 不一致。' }
Write-Host "源码提交 $commit 已按已固定的 SSH 主机指纹传输并校验。临时目录：$remote"
Write-Host "源码归档 SHA-256：$archiveHash；Rust 静态库 SHA-256：$coreHash"
