#!/bin/sh
# Build citace. N1/N2 = delka periody radku v bitovych dobach (N1*N2); OUT = adresar.
#   sh build.sh                 # 225*128 bitu = 0.2496 s/radek -> build/
#   N1=10 N2=8 OUT=build_fast sh build.sh   # zrychlena varianta pro simulaci
set -e
cd "$(dirname "$0")"
TOOLS="$(cd ../.. && pwd)/tools/oss-cad-suite"
[ -d "$TOOLS/bin" ] && export PATH="$TOOLS/bin:$TOOLS/lib:$PATH"
PY="${PY:-py -3}"
OUT="${OUT:-build}"
mkdir -p "$OUT"
$PY gen_rom.py --n1 "${N1:-225}" --n2 "${N2:-128}" --out rom_init.vh
cp rom_init.vh "$OUT/rom_init.vh"
yosys -q -l "$OUT/yosys.log" -p "read_verilog citac.v; synth_ice40 -top citac -json $OUT/citac.json"
nextpnr-ice40 --up5k --package sg48 --freq 12 --json "$OUT/citac.json" --pcf citac.pcf \
    --asc "$OUT/citac.asc" --log "$OUT/nextpnr.log" -q
grep -E 'ICESTORM_LC:|ICESTORM_RAM:|SB_IO:|SB_GB:' "$OUT/nextpnr.log" | head -4
grep -E 'Max frequency' "$OUT/nextpnr.log" | tail -1
LC=$(grep -E 'ICESTORM_LC:' "$OUT/nextpnr.log" | head -1 | sed -E 's/.*ICESTORM_LC: *([0-9]+)\/.*/\1/')
[ "$LC" = "0" ] || { echo "CHYBA: ICESTORM_LC = $LC"; exit 1; }
$PY check_asc.py "$OUT/citac.asc"
icepack "$OUT/citac.asc" "$OUT/citac.bin"
ls -l "$OUT/citac.bin"
