#!/bin/bash
# Local and CI build. Run from the unpacked source root with bash mac/build.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$(uname -s)" == Darwin ]] || { echo "Run on macOS." >&2; exit 1; }
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
for tool in git cmake ctest xcrun codesign ditto shasum; do command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 1; }; done
xcrun --find clang++
archs="arm64;x86_64"
build="$(mktemp -d "$PWD/build-mac.XXXXXX")"
stage="$build/stage"
echo "Build and test logs in $build"
cmake -S Extensions/N2NCore -B "$build" -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_OSX_ARCHITECTURES="$archs" -DCMAKE_OSX_DEPLOYMENT_TARGET=11.0 \
  -DBUILD_TESTING=ON
cmake --build "$build" --config Release --parallel 4
ctest --test-dir "$build" -C Release --output-on-failure
if command -v lua5.4 >/dev/null; then lua5.4 tests/chart_edit.lua
elif command -v lua >/dev/null && lua -e 'assert(_VERSION=="Lua 5.4")' 2>/dev/null; then lua tests/chart_edit.lua
else echo "Lua 5.4 test skipped (interpreter unavailable)"; fi
cmake --install "$build" --config Release --prefix "$stage"
lib="$stage/UserPlugins/reaper_n2n_core.dylib"
xcrun lipo -verify_arch arm64 x86_64 "$lib"
xcrun lipo -archs "$lib"
for cpu in arm64 x86_64; do
  xcrun nm -arch "$cpu" -gU "$lib" > "$build/exports-$cpu.txt"
  grep -E ' _ReaperPluginEntry$' "$build/exports-$cpu.txt"
done
codesign --force --sign - --timestamp=none "$lib"
codesign --verify --strict --verbose=2 "$lib"
mkdir -p out
archive="out/N2N-Core-0.4.0-rc.1-mac-universal.zip"
ditto -c -k --norsrc "$stage" "$archive"
shasum -a 256 "$archive" | tee "$archive.sha256"
echo "Ad hoc test build only. REAPER has not been modified."
