#!/bin/sh
# Spusti sadu simulaci post-PnR netlistu paralelne a vyhodnoti je.
# Predpoklada hotovy build/hello.asc (sh build.sh). Pouziti: sh sim/run_sims.sh
set -e
cd "$(dirname "$0")"
TOOLS="$(cd ../.. && pwd)/tools/oss-cad-suite"
[ -d "$TOOLS/bin" ] && export PATH="$TOOLS/bin:$TOOLS/lib:$PATH"
PY="${PY:-py -3}"
TEXT="${TEXT:-Hello, world!\\r\\n}"
CS="$TOOLS/share/yosys/ice40/cells_sim.v"
mkdir -p out
icebox_vlog -p ../hello.pcf -n chip -c ../build/hello.asc > ../build/post_pnr.v
TXREG=$(sed -n 's/^assign tx = \(n[0-9]*\);/\1/p' ../build/post_pnr.v)
echo "IO registr TX v netlistu: $TXREG"
iverilog -g2005 -DNO_ICE40_DEFAULT_ASSIGNMENTS -DTXREG=$TXREG -o out/tb.vvp tb.v ../build/post_pnr.v "$CS"

run() { name=$1; shift; vvp -n out/tb.vvp "$@" > out/$name.log 2>&1; }
run base       +ms=1100 &
run zeros50    +ms=1100 +zeros=50 &
run zeros400   +ms=1100 +zeros=400 &
run zrand7     +ms=1100 +zerosrand=7 &
run rand1      +ms=1600 +rand=1 &
run rand2      +ms=1600 +rand=2 &
run rand3      +ms=1600 +rand=3 &
run upset      +ms=1700 +upset_ms=600.123 +rand=11 &
wait
fail=0
for f in base zeros50 zeros400 zrand7 rand1 rand2 rand3; do
    echo "=== $f"; grep INFO out/$f.log || true
    $PY check_rx.py out/$f.log --text "$TEXT" --min 2 || fail=1
done
echo "=== upset (hodnoceno po 600.123 ms)"; grep INFO out/upset.log || true
$PY check_rx.py out/upset.log --text "$TEXT" --min 2 --after-ms 600.123 || fail=1
echo "celkem: $([ $fail = 0 ] && echo PASS || echo FAIL)"
exit $fail
