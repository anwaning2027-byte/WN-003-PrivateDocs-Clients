#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
out="$(python3 -c 'import os,sys; print(os.path.abspath(sys.argv[1]))' "${1:?an isolated build directory is required}")"
sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:?set ANDROID_HOME to an existing SDK}}"
ndk="$sdk/ndk/29.0.14206865"
tools="$sdk/build-tools/35.0.0"
gradle_version=8.10.2
distribution=gradle-8.10.2-bin.zip
distribution_sha=31c55713e40233a8303827ceb42ca48a47267a0ad4bab9177123121e71524c26

mkdir -p "$out/tools" "$out/candidate"
cd "$root"
if [[ ! -x "$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android28-clang" ||
      ! -f "$sdk/platforms/android-35/android.jar" ||
      ! -x "$tools/zipalign" || ! -x "$tools/apksigner" ||
      ! -x "$sdk/cmake/3.31.5/bin/cmake" ]]; then
    echo "Required SDK 35, Build Tools 35.0.0, NDK 29.0.14206865 and CMake 3.31.5 must be provisioned."
    exit 1
fi

export JAVA_HOME="${JAVA_HOME_17_X64:-${JAVA_HOME:?set JAVA_HOME to JDK 17}}"
export PATH="$JAVA_HOME/bin:$PATH"
export ANDROID_HOME="$sdk" ANDROID_SDK_ROOT="$sdk"
export GRADLE_USER_HOME="$out/gradle-user" CARGO_TARGET_DIR="$out/rust-target"
export CC_aarch64_linux_android="$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android28-clang"
export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$CC_aarch64_linux_android"

gradle="$out/tools/gradle-$gradle_version/bin/gradle"
if [[ ! -x "$gradle" ]]; then
    curl --fail --silent --show-error --location --retry 3 \
        "https://services.gradle.org/distributions/$distribution" --output "$out/tools/$distribution"
    (cd "$out/tools" && printf '%s  %s\n' "$distribution_sha" "$distribution" | sha256sum -c - &&
        unzip -q "$distribution")
fi

rustup toolchain install 1.96.0 --profile minimal --target aarch64-linux-android
export RUSTUP_TOOLCHAIN=1.96.0
python3 scripts/build_core.py android

python3 scripts/check_core_archives.py android
cargo test --manifest-path third_party/privatedocs-core/Cargo.toml --workspace --locked
"$gradle" -p apps/android --no-daemon --console=plain :app:testReleaseUnitTest :app:testDebugUnitTest :app:assembleRelease :app:assembleDebugAndroidTest
apk="$out/candidate/PrivateDocs-0.1.2-arm64-v8a-unsigned.apk"
"$tools/zipalign" -P 16 -f -v 4 apps/android/app/build/outputs/apk/release/app-release-unsigned.apk "$apk"
{
    printf 'Client commit: %s\n' "$(git rev-parse HEAD)"
    printf 'Rust core commit: %s; C ABI 1.0\n' "$(git -C third_party/privatedocs-core rev-parse HEAD)"
    rustc +1.96.0 --version
    java -version
    "$gradle" --version
    grep 'Pkg.Revision' "$ndk/source.properties" "$tools/source.properties"
    "$sdk/cmake/3.31.5/bin/cmake" --version
    python3 - "$root/apps/android/app/build/test-results" <<'PY'
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

for variant in ("testReleaseUnitTest", "testDebugUnitTest"):
    results = [ET.parse(p).getroot() for p in (Path(sys.argv[1]) / variant).glob("TEST-*.xml")]
    count = sum(int(item.attrib["tests"]) for item in results)
    if not count or any(int(item.attrib.get("failures", 0)) or int(item.attrib.get("errors", 0)) for item in results):
        raise SystemExit(f"Missing or failing tests: {variant}")
    print(f"{variant}: {count} tests passed")
PY
    echo 'Rust locked workspace test command passed; Android instrumentation APK built.'
    python3 scripts/check_android_apk.py "$apk"
    pillow=pillow-13.0.0-cp312-cp312-manylinux_2_27_x86_64.manylinux_2_28_x86_64.whl
    pillow_sha=42d63be3af4f9b951b199b0a9d23365d37ab14687e6d77b74940432c8515c4ca
    /usr/bin/python3 -c 'import sys; assert sys.version_info[:2] == (3, 12)'
    curl --fail --silent --show-error --location --retry 3 \
        "https://files.pythonhosted.org/packages/e6/99/fdf65cc539e266ab93546c261bdf98411fe165c6e4e13f9dbf597097192b/$pillow" \
        --output "$out/tools/$pillow"
    (cd "$out/tools" && printf '%s  %s\n' "$pillow_sha" "$pillow" | sha256sum --check -)
    unzip -q "$out/tools/$pillow" -d "$out/tools/pillow"
    PYTHONPATH="$out/tools/pillow" /usr/bin/python3 scripts/check_android_release.py "$apk"
    "$tools/zipalign" -c -P 16 -v 4 "$apk"
    (cd "$out/candidate" && sha256sum "$(basename "$apk")" > UNSIGNED.sha256)
} 2>&1 | tee "$out/candidate/Android-validation.txt"
