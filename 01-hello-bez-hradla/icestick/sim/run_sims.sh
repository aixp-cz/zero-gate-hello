#!/bin/sh
# Post-PnR simulace (sdili ../sim/tb.v a ../sim/check_rx.py). Predpoklada build/hello.asc.
# Scenare base a zeros400 nuluji/forcuji vsechny RAM stejne, takze na prirazeni
# jmen ram40_x_y k funkcim (M/E/P2/P1/D) nezalezi; rand/upset scenare zde nejsou.
set -e
cd "$(dirname "$0")/.."
TOOLS="$(cd ../.. && pwd)/tools/oss-cad-suite"
[ -d "$TOOLS/bin" ] && export PATH="$TOOLS/bin:$TOOLS/lib:$PATH"
PY="${PY:-py -3}"
mkdir -p sim/out
icebox_vlog -p hello.pcf -n chip -c build/hello.asc > build/post_pnr.v
TXREG=$(sed -n 's/^assign tx = \(n[0-9]*\);/\1/p' build/post_pnr.v)
set -- $(grep -o 'ram40_[0-9]*_[0-9]*' build/post_pnr.v | sort -u)
iverilog -g2005 -DNO_ICE40_DEFAULT_ASSIGNMENTS -DTXREG=$TXREG -DRM=$1 -DRE_=$2 -DRP2=$3 -DRP1=$4 -DRD=$5 \
    -o sim/out/tb.vvp ../sim/tb.v build/post_pnr.v "$TOOLS/share/yosys/ice40/cells_sim.v"
vvp -n sim/out/tb.vvp +ms=1100 > sim/out/base.log 2>&1 &
vvp -n sim/out/tb.vvp +ms=1100 +zeros=400 > sim/out/zeros400.log 2>&1 &
wait
fail=0
for f in base zeros400; do echo "=== $f"; grep INFO sim/out/$f.log || true
  $PY ../sim/check_rx.py sim/out/$f.log --min 2 || fail=1; done
echo "celkem: $([ $fail = 0 ] && echo PASS || echo FAIL)"; exit $fail
