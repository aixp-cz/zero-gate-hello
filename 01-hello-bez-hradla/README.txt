Hello world bez jedineho hradla -- iCESugar (iCE40UP5K-SG48)
=============================================================
Podrobnosti: NOTES.md

  sh build.sh            generator -> yosys -> nextpnr -> kontrola LC -> icepack -> icetime
  sh sim/run_sims.sh     simulace post-PnR netlistu (icebox_vlog + iverilog), ~3 min
  TEXT='Ahoj!\r\n' PERIOD_MS=1000 sh build.sh     jiny text / perioda

Vysledek: build/hello.bin  (nenahrava se automaticky)
Na desce: jumpery J1 (clk), J5 (UART) nasazene; terminal 115200 8N1.
