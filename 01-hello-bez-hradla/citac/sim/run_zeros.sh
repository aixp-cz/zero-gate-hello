#!/bin/sh
# Scenare "RAM po startu vraci nuly" (post-PnR, build_fast). Pouziti: sh sim/run_zeros.sh (z citac/)
set -e
cd "$(dirname "$0")/.."
TOOLS="$(cd ../.. && pwd)/tools/oss-cad-suite"
[ -d "$TOOLS/bin" ] && export PATH="$TOOLS/bin:$TOOLS/lib:$PATH"
PY="${PY:-py -3}"
N1=${N1:-10}; N2=${N2:-8}
B=build_fast
[ -f $B/citac.asc ] || { N1=$N1 N2=$N2 OUT=build_fast sh build.sh; cp build/rom_init.vh rom_init.vh 2>/dev/null || true; }
icebox_vlog -p citac.pcf -n chip -c $B/citac.asc > $B/post_pnr.v
TXREG=$(sed -n 's/^assign tx = \(n[0-9]*\);/\1/p' $B/post_pnr.v)
$PY sim/map_rams.py $B/citac.asc $N1 $N2 > sim/map.vh
CS="$TOOLS/share/yosys/ice40/cells_sim.v"
mkdir -p sim/out
iverilog -g2005 -DNO_ICE40_DEFAULT_ASSIGNMENTS -DTXREG=$TXREG -Isim -o sim/out/tb.vvp sim/tb.v $B/post_pnr.v "$CS"
LMS=$(py -3 -c "print($N1*$N2*104/12e3)")
MS=$(py -3 -c "import math; print(math.ceil($LMS*30))")
echo "perioda radku: $LMS ms, simulace $MS ms"
run() { n=$1; shift; vvp -n sim/out/tb.vvp +ms=$MS "$@" > sim/out/$n.log 2>&1; }
run z50 +zeros=50 &
run z400 +zeros=400 &
run zrand1 +zerosrand=1 &
run zrand2 +zerosrand=2 &
wait
fail=0
c() { n=$1; shift; echo "=== $n"; grep INFO sim/out/$n.log || true; $PY sim/check_lines.py sim/out/$n.log "$@" || fail=1; }
c z50; c z400; c zrand1; c zrand2
echo "celkem: $([ $fail = 0 ] && echo PASS || echo FAIL)"
exit $fail
