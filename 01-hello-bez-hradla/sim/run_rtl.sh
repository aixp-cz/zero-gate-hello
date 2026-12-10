#!/bin/sh
# RTL simulace (pred syntezou) -- pro porovnani s post-PnR. Pouziti: sh sim/run_rtl.sh
set -e
cd "$(dirname "$0")"
TOOLS="$(cd ../.. && pwd)/tools/oss-cad-suite"
[ -d "$TOOLS/bin" ] && export PATH="$TOOLS/bin:$TOOLS/lib:$PATH"
PY="${PY:-py -3}"
CS="$TOOLS/share/yosys/ice40/cells_sim.v"
mkdir -p out
iverilog -g2005 -DNO_ICE40_DEFAULT_ASSIGNMENTS -I.. \
    -DRM=h.ram_m -DRE_=h.ram_e -DRP2=h.ram_p2 -DRP1=h.ram_p1 -DRD=h.ram_d -DTXREG=h.io_tx.dout_q_0 \
    -o out/rtl.vvp tb.v rtl_chip.v ../hello.v "$CS"
vvp -n out/rtl.vvp +ms=1100 +zeros=50 > out/rtl.log 2>&1
$PY check_rx.py out/rtl.log --min 2
