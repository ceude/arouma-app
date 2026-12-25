#!/bin/bash
# Builds the art engine for iPhone and for the iPhone simulator: build/ArtEngine.xcframework
# Needs a Mac with Xcode and CMake (brew install cmake).
set -e
cd "$(dirname "$0")/.."; ROOT=$PWD
./scripts/fetch-deps.sh
JOBS=$(sysctl -n hw.ncpu)
one() {   # sdk
  local d=$ROOT/build/engine-$1 k=$ROOT/build/libs-$1 pre=()
  # the open source libraries never change: they are built once and kept
  [ -f "$k/libclipper2.a" ] && pre=(-DPREBUILT="$k")
  cmake -S Engine -B "$d" -G "Unix Makefiles" -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT="$1" -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=17.0 ${pre[@]+"${pre[@]}"} > "$d.log" 2>&1 || { tail -40 "$d.log"; exit 1; }
  cmake --build "$d" --target art -j "$JOBS" >> "$d.log" 2>&1 || { grep -E "error|Error" "$d.log" | head -40; exit 1; }
  [ ${#pre[@]} -gt 0 ] || { mkdir -p "$k"; cp "$d"/lib{skia,hb,clipper2}.a "$k/"; }
  xcrun --sdk "$1" libtool -static -o "$d/libArtEngine.a" "$d/libart.a" "$k"/lib{skia,hb,clipper2}.a 2>&1 | grep -v "has no symbols" || true
  test -f "$d/libArtEngine.a"
}
mkdir -p build/headers
one iphoneos
one iphonesimulator
cp Engine/include/arouma.h build/headers/
printf 'module ArtEngine {\n  header "arouma.h"\n  link "c++"\n  export *\n}\n' > build/headers/module.modulemap
rm -rf build/ArtEngine.xcframework
xcodebuild -create-xcframework -library build/engine-iphoneos/libArtEngine.a -headers build/headers -library build/engine-iphonesimulator/libArtEngine.a -headers build/headers -output build/ArtEngine.xcframework
du -sh build/ArtEngine.xcframework
