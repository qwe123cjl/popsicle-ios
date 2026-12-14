#!/bin/bash
# Build popsicle-hello on macOS: homebrew LLVM clang + ld.lld, no Android NDK.
set -euo pipefail
cd "$(dirname "$0")"
T=/opt/homebrew/opt/llvm/bin
LLD=/opt/homebrew/opt/lld/bin/ld.lld
PY=/opt/homebrew/bin/python3.12
out=out
mkdir -p $out
flags=(--target=aarch64-none-elf -O2 -ffreestanding -fno-builtin -nostdlib -fno-pic
       -fno-stack-protector -mgeneral-regs-only -mstrict-align -Wall -Wextra -Werror)
"$T/clang" "${flags[@]}" -c start.S -o $out/start.o
"$T/clang" "${flags[@]}" -c hello.c -o $out/hello.o
if "$T/llvm-readelf" -r $out/hello.o | grep -q R_AARCH64_ABS; then
	echo "absolute relocation in hello.c" >&2; exit 1
fi
"$LLD" -T hello.ld --build-id=none $out/start.o $out/hello.o -o $out/hello.elf
"$T/llvm-objcopy" -O binary $out/hello.elf $out/Image
$PY -I ../../tools/mkbootimg_v4.py $out/Image $out/hello-boot.img
$PY -I ../../tools/bootimg_info.py $out/hello-boot.img
shasum -a 256 $out/hello-boot.img
