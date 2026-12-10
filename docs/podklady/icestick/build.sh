#!/bin/sh
# Build portu na iCEstick (iCE40HX1K-TQ144). Nic nenahrava.
# hello.v je kopie ../hello.v, rom_init.vh z ../gen_rom.py --out icestick
set -e
cd "$(dirname "$0")"
TOOLS="$(cd ../.. && pwd)/tools/oss-cad-suite"
[ -d "$TOOLS/bin" ] && export PATH="$TOOLS/bin:$TOOLS/lib:$PATH"
PY="${PY:-py -3}"
mkdir -p build
$PY ../gen_rom.py --out . --text "${TEXT:-Hello, world!\\r\\n}" --period-ms "${PERIOD_MS:-500}"
yosys -q -l build/yosys.log -p "read_verilog hello.v; synth_ice40 -top hello -json build/hello.json"
nextpnr-ice40 --hx1k --package tq144 --freq 12 --seed 1 --json build/hello.json --pcf hello.pcf \
    --asc build/hello.asc --report build/report.json --log build/nextpnr.log -q
grep -E 'ICESTORM_LC:|ICESTORM_RAM:|SB_IO:|SB_GB:' build/nextpnr.log | head -4
grep -E 'Max frequency' build/nextpnr.log | tail -1
LC=$(grep -E 'ICESTORM_LC:' build/nextpnr.log | head -1 | sed -E 's/.*ICESTORM_LC: *([0-9]+)\/.*/\1/')
[ "$LC" = "0" ] || { echo "CHYBA: ICESTORM_LC = $LC"; exit 1; }
$PY ../check_asc.py build/hello.asc
icepack build/hello.asc build/hello.bin
ls -l build/hello.bin
icetime -d hx1k -P tq144 -p hello.pcf -t build/hello.asc > build/icetime.log 2>&1 || true
grep -E 'Total path delay|Timing estimate' build/icetime.log || true
