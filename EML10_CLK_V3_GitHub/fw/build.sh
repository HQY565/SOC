#!/bin/sh
set -eu
cd "$(dirname "$0")"
if command -v riscv64-unknown-elf-gcc >/dev/null; then
    set -- riscv64-unknown-elf-gcc -march=rv32i
elif command -v riscv-none-elf-gcc >/dev/null; then
    set -- riscv-none-elf-gcc -march=rv32i
else
    set -- zig cc -target riscv32-freestanding -mcpu=generic_rv32
fi
"$@" -mabi=ilp32 -Os -g0 -fno-stack-protector -fno-pic -fno-builtin -ffreestanding -mno-relax -msmall-data-limit=0 -nostdlib -Wl,-T,memory.ld boot.S main.c -o boot.elf
python3 image.py
