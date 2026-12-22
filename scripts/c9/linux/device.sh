#!/usr/bin/env bash
set -Eeuo pipefail
base=$PWD
work=$1
device=$2
out=$3
python3 -B linux/preflight.py "$work" INPUT-MANIFEST.txt "$device" --adapt
app_dir="$work/apps/harmonyos"
HARMONY_CLT_HOME=$base/command-line-tools
  cd "$app_dir"
  "$HARMONY_CLT_HOME/bin/ohpm" install --all
  "$HARMONY_CLT_HOME/bin/hvigorw" --mode project -p product=default -p buildMode=release -p debuggable=false assembleApp --no-daemon
  mapfile -t apps < <(find "$app_dir" -type f -name '*.app' -path '*/outputs/*' -print)
  if (( ${#apps[@]} != 1 )); then echo "$device 构建输出 .app 数量不是 1，拒绝猜测。" >&2; exit 3; fi

cd "$base"
python3 -B linux/verify.py "$work" "$device" "$apps" | tee "output/$device.verify.txt"
sha256sum "$work/apps/harmonyos/entry/src/main/module.json5" | cut -d' ' -f1 >"output/$device.module.sha256"
if [[ -e "$out" ]]; then cmp "$apps" "$out"; else install -m 600 -- "$apps" "$out"; fi
