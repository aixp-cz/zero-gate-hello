#!/bin/sh
# Post-PnR simulace citace. Zrychlena perioda radku (N1*N2 bitovych dob, default 10*8 = 80),
# jinak identicky design. Pouziti: sh sim/run_sims.sh   (z adresare citac/)
set -e
cd "$(dirname "$0")/.."
TOOLS="$(cd ../.. && pwd)/tools/oss-cad-suite"
[ -d "$TOOLS/bin" ] && export PATH="$TOOLS/bin:$TOOLS/lib:$PATH"
PY="${PY:-py -3}"
N1=${N1:-10}; N2=${N2:-8}
N1=$N1 N2=$N2 OUT=build_fast sh build.sh
cp build/rom_init.vh rom_init.vh 2>/dev/null || true
B=build_fast
icebox_vlog -p citac.pcf -n chip -c $B/citac.asc > $B/post_pnr.v
TXREG=$(sed -n 's/^assign tx = \(n[0-9]*\);/\1/p' $B/post_pnr.v)
echo "IO registr TX: $TXREG"
$PY sim/map_rams.py $B/citac.asc $N1 $N2 > sim/map.vh
CS="$TOOLS/share/yosys/ice40/cells_sim.v"
mkdir -p sim/out
iverilog -g2005 -DNO_ICE40_DEFAULT_ASSIGNMENTS -DTXREG=$TXREG -Isim -o sim/out/tb.vvp sim/tb.v $B/post_pnr.v "$CS"
LMS=$(py -3 -c "print($N1*$N2*104/12e3)")
MS=$(py -3 -c "import math; print(math.ceil($LMS*30))")
echo "perioda radku v simulaci: $LMS ms, simulace $MS ms"
run() { n=$1; shift; vvp -n sim/out/tb.vvp +ms=$MS "$@" > sim/out/$n.log 2>&1; }
run base &
run s9990 +start=9990 &
run s0095 +start=95 &
run rand1 +rand=1 &
run rand2 +rand=2 &
run rand3 +rand=3 &
run upset +rand=11 +upset_ms=7.3 &
wait
fail=0
c() { n=$1; shift; echo "=== $n"; grep INFO sim/out/$n.log || true; $PY sim/check_lines.py sim/out/$n.log "$@" || fail=1; }
c base --bad 0 --need 0009,0010
c s9990 --bad 0 --need 9999,0000
c s0095 --bad 0 --need 0099,0100
c rand1; c rand2; c rand3
c upset --after-ms 7.3 --min 15
echo "LED prechody (base): $(grep -c '^LED' sim/out/base.log)"
echo "celkem: $([ $fail = 0 ] && echo PASS || echo FAIL)"
exit $fail
