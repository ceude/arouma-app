#!/bin/bash
# dev.sh <name> <src files without .cpp, comma separated> <test file> : quick private build -> $AR_BUILD/dev/<name>/<name>
# AR_BUILD = CMake build folder with libskia.a, libhb.a, libclipper2.a (default: the path in Engine/.build-dir, else ../build)
# Only the listed engine files are compiled, so unfinished files of others never disturb you. Example:
#   ./dev.sh paint rng,gfx,geom,person,shapes,paint tests/paint_test.cpp && $AR_BUILD/dev/paint/paint <args>
set -e; cd "$(dirname "$0")"; B=${AR_BUILD:-$(cat .build-dir 2>/dev/null || echo "$PWD/../build")}; N=$1; D=$B/dev/$N; mkdir -p $D
INC="-Iinclude -Isrc -Ithird_party -Ithird_party/json -Ithird_party/skia -Ithird_party/harfbuzz/src -Ithird_party/clipper2/CPP/Clipper2Lib/include"
FL="-std=c++20 -O2 -DNDEBUG -DSK_TRIVIAL_ABI= -DSK_DISABLE_TRACING -DSK_GAMMA_APPLY_TO_A8 -Wall -Wno-sign-compare -Wno-unused-function -ffunction-sections -fdata-sections"
newest=$(ls -t src/*.h include/*.h | head -1); O=""; J=()
for f in ${2//,/ }; do o=$D/$f.o; O="$O $o"; if [ ! -f $o ] || [ src/$f.cpp -nt $o ] || [ "$newest" -nt $o ]; then J+=("src/$f.cpp $o"); fi; done
t=$D/$(basename $3 .cpp).t.o; if [ ! -f $t ] || [ $3 -nt $t ] || [ "$newest" -nt $t ]; then J+=("$3 $t"); fi
[ ${#J[@]} -gt 0 ] && printf '%s\n' "${J[@]}" | xargs -P 3 -L 1 sh -c 'clang++ '"$INC $FL"' -c "$0" -o "$1.tmp" && mv "$1.tmp" "$1"'
clang++ -o $D/$N $t $O $B/libskia.a $B/libhb.a $B/libclipper2.a -Wl,--gc-sections -lpthread
