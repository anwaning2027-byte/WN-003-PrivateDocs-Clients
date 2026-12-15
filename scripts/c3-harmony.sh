#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
: "${HARMONY_CLT_HOME:?Point HARMONY_CLT_HOME at the verified official 26.0.1 Linux x64 command-line-tools directory}"
: "${JAVA_HOME:?Set JAVA_HOME to a JDK 21 installation}"
clt="$(cd "$HARMONY_CLT_HOME" && pwd)"
export DEVECO_SDK_HOME="$clt/sdk"
export DEVECO_NODE_HOME="$clt/tool/node"
export PATH="$JAVA_HOME/bin:$clt/bin:$DEVECO_NODE_HOME/bin:$PATH"
if [[ ! -x "$DEVECO_NODE_HOME/bin/node" ]]; then
  echo "Bundled Linux Node.js is missing or not executable." >&2
  exit 2
fi
if [[ "$(uname -sm)" != "Linux x86_64" || ! -d "$DEVECO_SDK_HOME/default/hms/ets" ]]; then
  echo "Expected Linux x86_64 and the commercial HarmonyOS SDK component." >&2
  exit 2
fi
for tool in hvigorw ohpm; do
  case "$(command -v "$tool")" in
    "$clt"/*) ;;
    *) echo "$tool is missing from the official tool package" >&2; exit 2 ;;
  esac
done

check_disk() {
  df -h "$root" "$clt"
  local free_kib
  free_kib="$(df -Pk "$root" | awk 'END {print $4}')"
  if (( free_kib < 2 * 1024 * 1024 )); then
    echo "Insufficient remaining space on the build volume" >&2
    exit 2
  fi
}

cd "$root"
check_disk
java_version="$(java -version 2>&1)"
printf '%s\n' "$java_version"
if ! grep -Eq 'version "21([."]|$)' <<< "$java_version"; then
  echo "Expected JDK 21" >&2
  exit 2
fi
node --version
ohpm --version
archive="$root/artifacts/ohos/arm64-v8a/libwanning_privatedocs.a"
prebuilt_sha="${HARMONY_PREBUILT_CORE_SHA256:-}"
if [[ -n "$prebuilt_sha" ]]; then
  if [[ ! "$prebuilt_sha" =~ ^[a-f0-9]{64}$ ]]; then
    echo "Expected a lowercase SHA-256 for the supplied Rust archive." >&2
    exit 2
  fi
  printf '%s  %s\n' "$prebuilt_sha" "$archive" | sha256sum --check -
else
  rustc --version
fi

cd "$root/apps/harmonyos"
hap="$PWD/entry/build/default/outputs/default/entry-default-unsigned.hap"
if [[ -e "$hap" ]]; then
  echo "Use a fresh checkout for an unsigned build; HAP output already exists." >&2
  exit 2
fi
version="$(hvigorw -v)"
printf '%s\n' "$version"
if ! grep -Eq '(^|[^0-9.])6\.26\.22([^0-9.]|$)' <<< "$version"; then
  echo "Expected Hvigor 6.26.22 for Command Line Tools 26.0.1.450" >&2
  exit 2
fi
python3 "$root/scripts/sync_design.py" --check --harmony-runtime
if [[ -z "$prebuilt_sha" ]]; then
  python3 "$root/scripts/build_core.py" ohos
fi
python3 "$root/scripts/check_core_archives.py" ohos
check_disk
ohpm install --all
hvigorw --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon
check_disk
readelf="$DEVECO_SDK_HOME/default/openharmony/native/llvm/bin/llvm-readelf"
python3 "$root/scripts/check_harmony_hap.py" "$hap" "$readelf"
sha256sum "$hap"
