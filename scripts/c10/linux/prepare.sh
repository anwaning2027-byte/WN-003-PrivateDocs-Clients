#!/usr/bin/env bash
set -Eeuo pipefail
export JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64
export DEBIAN_FRONTEND=noninteractive
HARMONY_CLI_ARCHIVE=$PWD/cli.zip
HARMONY_CLT_HOME=$PWD/command-line-tools
HARMONY_CLI_SHA256=a884ba67162d1678a352fbe4eddb233042953429b5bd93802232e0feeb2022c3
if ! command -v unzip >/dev/null || ! command -v curl >/dev/null || [[ ! -x "$JAVA_HOME/bin/java" ]] || ! ldconfig -p | grep 'libGL.so.1' >/dev/null; then
  apt-get update
  apt-get install -y --no-install-recommends curl ca-certificates unzip openjdk-21-jdk-headless libgl1
fi
if [[ ! -f "$HARMONY_CLI_ARCHIVE" ]]; then
  [[ "$url" == https://contentcenter-vali-drcn.dbankcdn.cn/* || "$url" == https://developer.huawei.com/* ]] || exit 4
  if ! echo "$HARMONY_CLI_SHA256  cli.zip.part" | sha256sum -c --status - 2>/dev/null; then
    printf 'url = "%s"\n' "$url" | curl --proto '=https' --proto-redir '=https' -fsL --retry 2 --max-time 1200 --connect-timeout 20 -C - -K - -o cli.zip.part || { echo '官方下载中断，检查链接后续传'; exit 4; }
  fi
  echo "$HARMONY_CLI_SHA256  cli.zip.part" | sha256sum -c - || { mv cli.zip.part "rejected-$(date +%s).zip"; exit 4; }
  mv cli.zip.part cli.zip
fi
unset url
if [[ -f "$HARMONY_CLI_ARCHIVE" ]]; then
  printf '%s  %s\n' "$HARMONY_CLI_SHA256" "$HARMONY_CLI_ARCHIVE" | sha256sum --check -
  CLI_VALIDATION='official-zip-sha256-verified'
  if [[ ! -x "$HARMONY_CLT_HOME/bin/hvigorw" ]]; then
    if [[ -e "$HARMONY_CLT_HOME" ]]; then echo 'CLI 目标已存在但 Hvigor 缺失，拒绝混合覆盖。' >&2; exit 2; fi
    stage=$(mktemp -d "$PWD/sdk.XXXXXXXX")
    unzip -q "$HARMONY_CLI_ARCHIVE" -d "$stage"
    mapfile -t roots < <(find "$stage" -type f -path '*/bin/ohpm' -printf '%h\n' | sed 's#/bin$##' | while read -r d; do if [[ -x "$d/bin/hvigorw" && -d "$d/sdk/default/hms/ets" ]]; then echo "$d"; fi; done)
    if (( ${#roots[@]} != 1 )); then echo 'ZIP 中有效 CLI 根目录不是唯一；拒绝猜测。' >&2; exit 2; fi
    cli_root="${roots[0]}"
    for required in bin/ohpm tool/node/bin/node sdk/default/hms/ets; do [[ -e "$cli_root/$required" ]] || { echo "嵌套 CLI/商业 SDK 缺少组件：$required" >&2; exit 2; }; done
    mkdir -p "$(dirname "$HARMONY_CLT_HOME")"
    mv -- "$cli_root" "$HARMONY_CLT_HOME"
  fi
else
  echo '必须保留并核验官方 SDK ZIP。' >&2; exit 2
fi
export DEVECO_SDK_HOME="$HARMONY_CLT_HOME/sdk"
export DEVECO_NODE_HOME="$HARMONY_CLT_HOME/tool/node"
export PATH="$JAVA_HOME/bin:$HARMONY_CLT_HOME/bin:$DEVECO_NODE_HOME/bin:$PATH"
for path in "$DEVECO_SDK_HOME/default/hms/ets" "$HARMONY_CLT_HOME/bin/ohpm" "$HARMONY_CLT_HOME/bin/hvigorw" "$DEVECO_NODE_HOME/bin/node"; do [[ -e "$path" ]] || { echo "官方 CLI/商业 SDK 组件缺失：$path" >&2; exit 2; }; done
export LD_LIBRARY_PATH="$DEVECO_SDK_HOME/default/hms/toolchains/lib:$DEVECO_SDK_HOME/default/openharmony/toolchains/lib:$DEVECO_SDK_HOME/default/openharmony/ets/build-tools/ets-loader/bin/lib"
export CMAKE_BUILD_PARALLEL_LEVEL=2
java -version
node --version
ohpm --version
python3 --version
echo "CLI 26.0.1.450"

"$HARMONY_CLT_HOME/bin/hvigorw" -v | tee "output/hvigor-version.txt"
grep -Eq '(^|[^0-9.])6\.26\.22([^0-9.]|$)' "output/hvigor-version.txt"

java -version 2>&1 | grep 'version "21\.'
node -v | grep -Fx v24.14.1
ohpm --version | grep -F '26.0.1.220'
