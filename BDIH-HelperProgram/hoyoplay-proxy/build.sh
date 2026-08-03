#!/bin/sh
set -eu

project_root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
helper_dir="$project_root/BDIH-HelperProgram/hoyoplay-proxy"
source_path="$helper_dir/hoyoplay-proxy.c"
output_dir="$helper_dir/build"
output_path="$output_dir/hoyoplay-proxy.exe"
default_compiler="$project_root/toolchains/llvm-mingw/bin/x86_64-w64-mingw32-clang"
compiler=${HOYOPLAY_PROXY_CC:-$default_compiler}

if [ ! -x "$compiler" ]; then
  echo "HoYoPlay proxy cross compiler was not found: $compiler" >&2
  echo "Set HOYOPLAY_PROXY_CC to an x86_64-w64-mingw32 C compiler." >&2
  exit 1
fi

mkdir -p "$output_dir"

"$compiler" \
  -Os \
  -s \
  -municode \
  -mwindows \
  -Wall \
  -Wextra \
  -o "$output_path" \
  "$source_path"

file "$output_path"
