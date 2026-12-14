#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
out="$(python3 -c 'import os,sys; print(os.path.abspath(sys.argv[1]))' "${1:?an isolated build directory is required}")"
mkdir -p "$out/candidate"
cd "$root"

xcodebuild -version
rustup toolchain install 1.96.0 --profile minimal --target aarch64-apple-ios --target aarch64-apple-ios-sim
export CARGO_TARGET_DIR="$out/rust-target"
python3 scripts/build_core.py ios --ios-simulator-arch arm64

for sdk in iphonesimulator iphoneos; do
    xcodebuild -project apps/ios/PrivateDocs.xcodeproj -target PrivateDocs -configuration Debug \
        -sdk "$sdk" -arch arm64 CONFIGURATION_BUILD_DIR="$out/$sdk" \
        CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build 2>&1 | tee "$out/$sdk.xcode.log"
done

{
    git rev-parse HEAD
    xcodebuild -version
    rustc +1.96.0 --version
    for sdk in iphonesimulator iphoneos; do
        product="$out/$sdk/PrivateDocs.app"
        file "$product/PrivateDocs"
        [[ "$(xcrun lipo -archs "$product/PrivateDocs")" == arm64 ]]
        xcrun vtool -show-build "$product/PrivateDocs" | tee "$out/$sdk.platform.txt"
        if [[ "$sdk" == iphonesimulator ]]; then
            grep -E 'platform[[:space:]]+IOSSIMULATOR$' "$out/$sdk.platform.txt"
        else
            grep -E 'platform[[:space:]]+IOS$' "$out/$sdk.platform.txt"
        fi
        xcrun nm -gU "$product/PrivateDocs" | grep -E ' _wnpd_(abi_version|job_run|session_open|release)$'
        [[ -s "$product/runtime/samples/document.png" && -s "$product/runtime/licenses/MIT.txt" ]]
        [[ ! -e "$product/embedded.mobileprovision" ]]
    done
    ditto -c -k --keepParent "$out/iphonesimulator/PrivateDocs.app" "$out/candidate/PrivateDocs-iphonesimulator.zip"
    (cd "$out/candidate" && shasum -a 256 PrivateDocs-iphonesimulator.zip | tee SHA256SUMS)
} 2>&1 | tee "$out/candidate/iOS-validation.txt"
