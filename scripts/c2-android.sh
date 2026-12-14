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
python3 scripts/build_core.py android
"$gradle" -p apps/android --no-daemon --console=plain :app:assembleDebug
candidate=PrivateDocs-debug-arm64-v8a.apk
cp apps/android/app/build/outputs/apk/debug/app-debug.apk "$out/candidate/$candidate"

report="$out/candidate/Android-validation.txt"
{
    git rev-parse HEAD
    rustc +1.96.0 --version
    java -version
    "$gradle" --version
    grep 'Pkg.Revision' "$ndk/source.properties" "$tools/source.properties"
    "$sdk/cmake/3.31.5/bin/cmake" --version
    "$tools/apksigner" verify --verbose --print-certs "$out/candidate/$candidate"
    "$tools/zipalign" -c -P 16 -v 4 "$out/candidate/$candidate"
    python3 scripts/check_android_apk.py "$out/candidate/$candidate"
    "$tools/aapt" dump badging "$out/candidate/$candidate" | grep -E '^(package|sdkVersion|targetSdkVersion|native-code):'
    (cd "$out/candidate" && sha256sum "$candidate" | tee SHA256SUMS)
} 2>&1 | tee "$report"
