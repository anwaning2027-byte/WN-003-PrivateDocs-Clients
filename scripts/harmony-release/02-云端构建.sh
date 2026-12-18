#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
: "${WN003_RUN_ROOT:?请把 RUN_ROOT 指向本次已传输的 C7 运行目录}"
: "${HARMONY_CLT_HOME:?请设置官方 CLI 26.0.1.450 解压目录}"
: "${HARMONY_CLI_ARCHIVE:?请设置官方 CLI ZIP 路径}"
: "${HARMONY_CLI_URL_FILE:=/root/.config/wn003/huawei-cli-url.txt}"
: "${JAVA_HOME:?请设置已验证的 JDK 21 路径}"
: "${HARMONY_CLI_SHA256:=a884ba67162d1678a352fbe4eddb233042953429b5bd93802232e0feeb2022c3}"
: "${CORE_SHA256:=7d59608f66048e159c05f22e96521642f448c6b8ce8d2c46d538ed9e1455aeff}"
case "$WN003_RUN_ROOT" in /opt/wanning/wn003-harmony-c7/runs/C7-*) ;; *) echo '运行目录不在 WN-003 白名单内。' >&2; exit 2;; esac
mkdir -p "$WN003_RUN_ROOT/logs" "$WN003_RUN_ROOT/output"
if compgen -G "$WN003_RUN_ROOT/output/*.app" >/dev/null; then echo '已有 App Pack，拒绝覆盖；请使用新的 RunId。' >&2; exit 2; fi
if [[ -e "$WN003_RUN_ROOT/output/SHA256SUMS.txt" ]]; then echo '已有 SHA256SUMS，拒绝覆盖；请使用新的 RunId。' >&2; exit 2; fi
exec > >(tee -a "$WN003_RUN_ROOT/logs/build.log") 2>&1
trap 'rc=$?; for f in "$WN003_RUN_ROOT"/.curl.*; do [[ -e "$f" ]] && rm -f -- "$f"; done; printf "exit_code=%s\n" "$rc" > "$WN003_RUN_ROOT/logs/build.exit"; if [[ -f "$WN003_RUN_ROOT/logs/build.log" && -f "$WN003_RUN_ROOT/output/BUILD-METADATA.txt" ]]; then for f in logs/build.log logs/build.exit logs/hvigor-version.txt output/BUILD-METADATA.txt; do h=$(sha256sum "$WN003_RUN_ROOT/$f" | cut -d " " -f1); printf "%s  %s\n" "$h" "${f##*/}" >> "$WN003_RUN_ROOT/output/SHA256SUMS.txt"; done; fi; exit "$rc"' EXIT
echo '开始 HarmonyOS NEXT C7 Release 构建；不签名，不构建其他平台。'
uname -sm
df -h /
free -h
if [[ "$(uname -sm)" != 'Linux x86_64' ]]; then echo '仅支持已验收的 Linux x86_64 环境。' >&2; exit 2; fi
total_kib=$(df -Pk / | awk 'END{print $2}')
free_kib=$(df -Pk / | awk 'END{print $4}')
if (( total_kib < 100*1024*1024 || free_kib < 20*1024*1024 )); then echo '官方 100 GiB 环境要求或 20 GiB 可用空间保护线不满足。' >&2; exit 2; fi
if [[ ! -x "$JAVA_HOME/bin/java" ]]; then echo 'JDK 21 未就绪。' >&2; exit 2; fi
if ! "$JAVA_HOME/bin/java" -version 2>&1 | grep -Eq 'version "21([.]|\")'; then echo '需要 JDK 21。' >&2; exit 2; fi
if [[ ! -f "$HARMONY_CLI_ARCHIVE" && ! -x "$HARMONY_CLT_HOME/bin/hvigorw" ]]; then
  if [[ ! -f "$HARMONY_CLI_URL_FILE" || "$(stat -c '%a' "$HARMONY_CLI_URL_FILE")" != 600 ]]; then echo '缺少官方 URL 文件，或其权限不是 600。' >&2; exit 2; fi
  url=$(<"$HARMONY_CLI_URL_FILE")
  if [[ "$url" != https://contentcenter-vali-drcn.dbankcdn.cn/* && "$url" != https://developer.huawei.com/* ]]; then echo '拒绝非华为官方 HTTPS 下载源。' >&2; exit 2; fi
  if [[ "$url" == *'"'* || "$url" == *$'\n'* ]]; then echo '官方下载链接格式异常，拒绝写入 curl 配置。' >&2; exit 2; fi
  curl_cfg=$(mktemp "$WN003_RUN_ROOT/.curl.XXXXXX")
  chmod 600 "$curl_cfg"
  printf 'url = "%s"\n' "$url" > "$curl_cfg"
  unset url
  curl --fail --silent --show-error --location --retry 3 --continue-at - --config "$curl_cfg" --output "$HARMONY_CLI_ARCHIVE.part"
  rm -f -- "$curl_cfg"
  mv -- "$HARMONY_CLI_ARCHIVE.part" "$HARMONY_CLI_ARCHIVE"
fi
if [[ -f "$HARMONY_CLI_ARCHIVE" ]]; then
  printf '%s  %s\n' "$HARMONY_CLI_SHA256" "$HARMONY_CLI_ARCHIVE" | sha256sum --check -
  CLI_VALIDATION='official-zip-sha256-verified'
  if [[ ! -x "$HARMONY_CLT_HOME/bin/hvigorw" ]]; then
    if [[ -d "$HARMONY_CLT_HOME" ]] && find "$HARMONY_CLT_HOME" -mindepth 1 -print -quit | grep -q .; then echo 'CLI 目标目录非空且 Hvigor 缺失，拒绝混合解压。' >&2; exit 2; fi
    mkdir -p "$HARMONY_CLT_HOME"
    unzip -q "$HARMONY_CLI_ARCHIVE" -d "$HARMONY_CLT_HOME"
  fi
elif [[ -x "$HARMONY_CLT_HOME/bin/hvigorw" ]]; then
  echo '复用既有 CLI 安装；将核对 Hvigor、Node、ohpm 与商业 SDK 组件版本。'
  CLI_VALIDATION='existing-install-version-checked; official-zip-hash-from-C5-record'
else
  echo '官方 CLI ZIP 与已安装 CLI 均不存在。' >&2; exit 2
fi
export DEVECO_SDK_HOME="$HARMONY_CLT_HOME/sdk"
export DEVECO_NODE_HOME="$HARMONY_CLT_HOME/tool/node"
export PATH="$JAVA_HOME/bin:$HARMONY_CLT_HOME/bin:$DEVECO_NODE_HOME/bin:$PATH"
for path in "$DEVECO_SDK_HOME/default/hms/ets" "$HARMONY_CLT_HOME/bin/ohpm" "$HARMONY_CLT_HOME/bin/hvigorw" "$DEVECO_NODE_HOME/bin/node"; do [[ -e "$path" ]] || { echo "官方 CLI/商业 SDK 组件缺失：$path" >&2; exit 2; }; done
[[ -f "$HARMONY_CLI_URL_FILE" ]] && rm -f -- "$HARMONY_CLI_URL_FILE"
"$HARMONY_CLT_HOME/bin/hvigorw" -v | tee "$WN003_RUN_ROOT/logs/hvigor-version.txt"
grep -Eq '(^|[^0-9.])6\.26\.22([^0-9.]|$)' "$WN003_RUN_ROOT/logs/hvigor-version.txt"
archive="$WN003_RUN_ROOT/source-with-core.tar.gz"
[[ -f "$archive" ]] || { echo '未收到源码归档。' >&2; exit 2; }
mkdir -p "$WN003_RUN_ROOT/source"
tar -xzf "$archive" -C "$WN003_RUN_ROOT/source"
core="$WN003_RUN_ROOT/source/artifacts/ohos/arm64-v8a/libwanning_privatedocs.a"
printf '%s  %s\n' "$CORE_SHA256" "$core" | sha256sum --check -
build_one() {
  local device="$1" work="$WN003_RUN_ROOT/$device" app_dir out
  mkdir -p "$work"
  cp -a "$WN003_RUN_ROOT/source/." "$work/"
  if [[ "$device" == tablet ]]; then
    python3 - "$work/apps/harmonyos/entry/src/main/module.json5" <<'PY'
import pathlib, re, sys
p=pathlib.Path(sys.argv[1]); s=p.read_text(encoding='utf-8')
n=re.sub(r'("deviceTypes"\s*:\s*\[\s*)"phone"(\s*\])',r'\1"tablet"\2',s,count=1)
if n == s: raise SystemExit('找不到唯一 phone deviceTypes 配置，停止')
p.write_text(n,encoding='utf-8')
PY
  fi
  app_dir="$work/apps/harmonyos"
  python3 "$work/scripts/sync_design.py" --check --harmony-runtime
  python3 "$work/scripts/check_core_archives.py" ohos
  cd "$app_dir"
  "$HARMONY_CLT_HOME/bin/ohpm" install --all
  "$HARMONY_CLT_HOME/bin/hvigorw" --mode project -p product=default -p buildMode=release -p debuggable=false assembleApp --no-daemon
  mapfile -t apps < <(find "$app_dir" -type f -name '*.app' -path '*/outputs/*' -print)
  if (( ${#apps[@]} != 1 )); then echo "$device 构建输出 .app 数量不是 1，拒绝猜测。" >&2; exit 3; fi
  out="$WN003_RUN_ROOT/output/PrivateDocs-0.1.1-$device-arm64-release-unsigned.app"
  if [[ -e "$out" ]]; then echo "拒绝覆盖已存在产物：$out" >&2; exit 3; fi
  install -m 600 -- "${apps[0]}" "$out"
  python3 "$work/scripts/check_harmony_release_app.py" "$out" --device "$device"
  sha256sum "$out" | awk -v n="${out##*/}" '{print $1 "  " n}' | tee -a "$WN003_RUN_ROOT/output/SHA256SUMS.txt"
  cd "$WN003_RUN_ROOT"
}
build_one phone
build_one tablet
printf 'source_sha256=%s\ncore_sha256=%s\ncli_sha256=%s\ncli_validation=%s\n' "$(sha256sum "$archive" | cut -d ' ' -f1)" "$CORE_SHA256" "$HARMONY_CLI_SHA256" "$CLI_VALIDATION" > "$WN003_RUN_ROOT/output/BUILD-METADATA.txt"
sha256sum "$WN003_RUN_ROOT/output/BUILD-METADATA.txt" | awk '{print $1 "  BUILD-METADATA.txt"}' >> "$WN003_RUN_ROOT/output/SHA256SUMS.txt"
echo '两份未签名 Release App Pack 均完成结构、版本、设备、权限及 SHA-256 检查。未签名，待本机签名与真机验收。'
