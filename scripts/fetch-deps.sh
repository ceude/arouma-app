#!/bin/bash
# Downloads the three open source libraries the art engine is built from, each at a fixed commit.
set -e
cd "$(dirname "$0")/../Engine/third_party"
get() {   # folder, repository, commit
  if [ -e "$1/.git" ] && [ "$(git -C "$1" rev-parse HEAD 2>/dev/null)" = "$3" ]; then echo "$1: ready"; return; fi
  if [ -L "$1" ]; then echo "$1: linked"; return; fi
  rm -rf "$1"; mkdir -p "$1"; git -C "$1" init -q; git -C "$1" remote add origin "$2"
  for try in 1 2 3 4; do git -C "$1" fetch -q --depth 1 origin "$3" && break; [ $try = 4 ] && exit 1; sleep $((try * 5)); done
  git -C "$1" -c advice.detachedHead=false checkout -q FETCH_HEAD; echo "$1: $3"
}
get skia https://github.com/google/skia f90eef9db6d7695d2a77bb4e3de14be57198373d
get harfbuzz https://github.com/harfbuzz/harfbuzz d6a0c484180650f36a974c1bc5d52992a80987b7
get clipper2 https://github.com/AngusJohnson/Clipper2 4be4655694d7e15e76ac6bfe9024fa534eed3428
