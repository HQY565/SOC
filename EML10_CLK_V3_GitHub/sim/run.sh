#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
python3 sim/verify_image.py
U=$(python3 -c 'import unicorn,os; print(os.path.dirname(unicorn.__file__))')
export LD_LIBRARY_PATH="$U/lib:${LD_LIBRARY_PATH:-}"
mkdir -p build evidence
verilator --cc --exe --build -j 3 --Mdir build/unit --top-module pb2_eml10_axi4lite rtl/*.sv rtl/*.v "$PWD/sim/test_axi.cpp"
./build/unit/Vpb2_eml10_axi4lite >build/unit.txt
cat build/unit.txt
verilator --cc --exe --build -j 3 -DEML_SHORT_TEST --Mdir build/boot --top-module pb2_eml10_axi4lite rtl/*.sv rtl/*.v "$PWD/sim/boot_test.cpp" -CFLAGS "-I$U/include" -LDFLAGS "$U/lib/libunicorn.so.2"
./build/boot/Vpb2_eml10_axi4lite >build/cpu.txt
cat build/cpu.txt
gcc -std=c11 -O2 -c sw/cordic_sw.c -o build/sw.o
verilator --cc --exe --build -j 3 --Mdir build/sweep --top-module pb2_eml10_axi4lite rtl/*.sv rtl/*.v "$PWD/sim/sweep.cpp" "$PWD/build/sw.o"
./build/sweep/Vpb2_eml10_axi4lite >build/sweep.txt
cat build/sweep.txt
