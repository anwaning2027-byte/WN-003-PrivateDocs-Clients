#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
cd "$(dirname "$0")/.."
exec 9>.lock
flock -n 9 || exit 9
[[ ! -f SHA256SUMS.txt ]] || exit 0
mkdir -p output
exec >>output/build.log 2>&1
finish(){
  rc=$?
  trap - EXIT
  printf 'exit_code=%s\n' "$rc" >output/build.exit
  if ((rc==0)); then
    sha256sum output/* sources/source-with-core.tar.gz INPUT-MANIFEST.txt linux/* UPLOAD.txt >.sums
    mv .sums SHA256SUMS.txt
  fi
  exit "$rc"
}
trap finish EXIT
echo "C10 启动 $(date -u)"
IFS= read -r url
sha256sum -c UPLOAD.txt
. /etc/os-release
[[ "$ID" == ubuntu && "$VERSION_ID" == 24.04 && $(uname -m) == x86_64 && $EUID == 0 ]]
df -h .; free -h
df -Pk . | awk 'END{exit !($2>=104857600 && $4>=20971520)}'
python3 -c 'import sys; assert sys.version_info >= (3,12)'
workspace=$(mktemp -d "$PWD/work.XXXXXXXX")
python3 -B linux/preflight.py "$workspace/source" INPUT-MANIFEST.txt universal --unpack sources/source-with-core.tar.gz
source linux/prepare.sh
{ uname -smr; echo "$PRETTY_NAME"; nproc; free -h; df -h .; ldd --version; java -version; node -v; ohpm --version; python3 --version; dpkg-query -W libgl1 unzip; } >output/environment.txt 2>&1
cp "$workspace/source/C10-BUILD-INPUT.txt" output/BUILD-METADATA.txt
printf 'source_sha256=%s\ncli_sha256=%s\ncli_version=26.0.1.450\n' "$(sha256sum sources/source-with-core.tar.gz | cut -d' ' -f1)" "$HARMONY_CLI_SHA256" >>output/BUILD-METADATA.txt
for device in universal; do
  out="output/PrivateDocs-0.1.4-$device-arm64-release-unsigned.app"
  if [[ -f output/$device.sha256 ]]; then
    sha256sum -c "output/$device.sha256"
    echo "$device 已核验，跳过重复编译"
    continue
  fi
  work="$workspace/$device"
  cp -a "$workspace/source" "$work"
  echo "开始 $device"
  if bash linux/device.sh "$work" "$device" "$out"; then
    echo 0 >"output/$device.exit"
    sha256sum "$out" >"output/$device.sha256.tmp"
    mv "output/$device.sha256.tmp" "output/$device.sha256"
  else
    rc=$?
    echo "$rc" >"output/$device.exit"
    exit "$rc"
  fi
done
echo 完成通用单包未签名构建
