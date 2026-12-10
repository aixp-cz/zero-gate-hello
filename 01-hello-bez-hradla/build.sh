#!/bin/sh
# Build + overeni "Hello world bez jedineho hradla" (Git Bash / Linux).
# Nic nenahrava do desky. Pouziti:
#   sh build.sh                          # vychozi text
#   TEXT='Ahoj\r\n' PERIOD_MS=1000 sh build.sh
set -e
cd "$(dirname "$0")"
TOOLS="$(cd .. && pwd)/tools/oss-cad-suite"
if [ -d "$TOOLS/bin" ]; then
    export PATH="$TOOLS/bin:$TOOLS/lib:$PATH"
fi
PY="${PY:-py -3}"
mkdir -p build

echo "== generator"
$PY gen_rom.py --text "${TEXT:-Hello, world!\\r\\n}" --period-ms "${PERIOD_MS:-500}"

echo "== yosys"
yosys -q -l build/yosys.log -p "read_verilog hello.v; synth_ice40 -top hello -json build/hello.json"

echo "== nextpnr-ice40"
nextpnr-ice40 --up5k --package sg48 --freq 12 --json build/hello.json --pcf hello.pcf \
    --asc build/hello.asc --report build/report.json --log build/nextpnr.log -q
grep -E 'ICESTORM_LC:|ICESTORM_RAM:|SB_IO:|SB_GB:' build/nextpnr.log | head -4
grep -E 'Max frequency' build/nextpnr.log | tail -1

LC=$(grep -E 'ICESTORM_LC:' build/nextpnr.log | head -1 | sed -E 's/.*ICESTORM_LC: *([0-9]+)\/.*/\1/')
if [ "$LC" != "0" ]; then
    echo "CHYBA: ICESTORM_LC = $LC (cil je 0)"; exit 1
fi
# nezavisla kontrola primo z .asc (icestorm, ne nextpnr)
icebox_stat -v build/hello.asc > build/icebox_stat.log 2>&1 || true
cat build/icebox_stat.log
$PY check_asc.py build/hello.asc

echo "== icepack"
icepack build/hello.asc build/hello.bin
ls -l build/hello.bin

echo "== icetime"
icetime -d up5k -P sg48 -p hello.pcf -t build/hello.asc > build/icetime.log 2>&1 || true
grep -E 'Total path delay|Timing estimate' build/icetime.log || true
