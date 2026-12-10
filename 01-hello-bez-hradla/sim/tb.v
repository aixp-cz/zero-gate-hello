// Testbench nad POST-PnR netlistem (icebox_vlog z build/hello.asc) + cells_sim.v.
// UART prijimac 115200 8N1 (nominalni rychlost, ne delic designu) vypisuje
// prijate bajty:  "RX <cas_ns> <hex> <stop_ok>".
//
// Rezimy (plusargy):
//   +zeros=N          vsechny RAM vraceji prvnich N taktu nuly (force RDATA_I=0),
//                     pak se uvolni -- model "BRAM po konfiguraci cte nuly"
//   +zerosrand=S      jako zeros, ale kazda RAM ma vlastni nahodne N (0..400), seed S
//   +rand=S           start z nahodneho obsahu vystupnich registru vsech RAM (seed S)
//   +upset_ms=T       v case T ms prepise vystupni registry vsech RAM nahodnymi hodnotami
//   +ms=T             delka simulace v ms (vychozi 1200)
// jmena instanci RAM v post-PnR netlistu (icebox_vlog: ram40_<x>_<y>); pro RTL simulaci
// se predefinuji (viz sim/run_rtl.sh)
`ifndef RM
`define RM  ram40_6_1
`define RE_ ram40_6_3
`define RP2 ram40_6_5
`define RP1 ram40_6_7
`define RD  ram40_6_9
`endif
`timescale 1ns/1ps
module tb;
    reg clk = 0;
    always #41.6667 clk = ~clk;          // 12 MHz

    wire tx;
    wire one_pin;
    assign (weak1, weak0) one_pin = 1'b1;  // pull-up (+ 10k na desce)

    chip dut (.clk(clk), .one_pin(one_pin), .tx(tx));

    // ---------------------------------------------------------------- stimuly
    integer seed, n, ms, i, nz0, nz1, nz2, nz3, nz4;
    real upset_ms;

    task set_all(input [79:0] v);
        begin
            dut.`RM.RDATA_I = v[15:0];
            dut.`RE_.RDATA_I = v[31:16];
            dut.`RP2.RDATA_I = v[47:32];
            dut.`RP1.RDATA_I = v[63:48];
            dut.`RD.RDATA_I = v[79:64];
        end
    endtask

    initial begin
        if (!$value$plusargs("ms=%d", ms)) ms = 1200;
        // vychozi stav vystupnich registru po konfiguraci = 0 (RAM i IO registr TX;
        // jmeno IO registru generuje icebox_vlog, predava se jako -DTXREG=...)
        set_all(80'd0);
        dut.`TXREG = 1'b0;
        if ($value$plusargs("rand=%d", seed)) begin
            set_all({$random(seed), $random(seed), $random(seed)});
            dut.`TXREG = $random(seed);
            $display("INFO start z nahodnych stavu: M=%h E=%h P2=%h P1=%h D=%h",
                dut.`RM.RDATA_I, dut.`RE_.RDATA_I, dut.`RP2.RDATA_I,
                dut.`RP1.RDATA_I, dut.`RD.RDATA_I);
        end
        if ($value$plusargs("zeros=%d", n)) begin
            nz0 = n; nz1 = n; nz2 = n; nz3 = n; nz4 = n;
        end else if ($value$plusargs("zerosrand=%d", seed)) begin
            nz0 = {$random(seed)} % 401; nz1 = {$random(seed)} % 401; nz2 = {$random(seed)} % 401;
            nz3 = {$random(seed)} % 401; nz4 = {$random(seed)} % 401;
        end else begin
            nz0 = 0; nz1 = 0; nz2 = 0; nz3 = 0; nz4 = 0;
        end
        $display("INFO nuly po startu [takty] M=%0d E=%0d P2=%0d P1=%0d D=%0d", nz0, nz1, nz2, nz3, nz4);
    end

    // nuly: force po zadany pocet taktu, kazda RAM zvlast
`define ZERO_FOR(INST, N) \
    initial begin \
        #1; if (N > 0) begin force dut.INST.RDATA_I = 16'h0000; \
        repeat (N) @(posedge clk); #1 release dut.INST.RDATA_I; end end
    `ZERO_FOR(`RM, nz0)
    `ZERO_FOR(`RE_, nz1)
    `ZERO_FOR(`RP2, nz2)
    `ZERO_FOR(`RP1, nz3)
    `ZERO_FOR(`RD, nz4)

    initial begin
        if ($value$plusargs("upset_ms=%f", upset_ms)) begin
            if (!$value$plusargs("rand=%d", seed)) seed = 1;
            #(upset_ms * 1e6);
            @(negedge clk);
            set_all({$random(seed), $random(seed), $random(seed)});
            $display("INFO %0t upset: M=%h E=%h P2=%h P1=%h D=%h", $time,
                dut.`RM.RDATA_I, dut.`RE_.RDATA_I, dut.`RP2.RDATA_I,
                dut.`RP1.RDATA_I, dut.`RD.RDATA_I);
        end
    end

    initial begin
        #1;
        #(ms * 1.0e6);
        $display("END %0t", $time);
        $finish;
    end

    // ---------------------------------------------------------------- UART RX
    localparam real BIT = 1.0e9 / 115200.0;
    reg [7:0] b;
    reg stop_ok;
    integer k;
    initial begin
        // pred koncem konfigurace byla linka v klidu (pull-up v iCELinku), takze
        // nula na TX hned po startu je pro prijimac sestupna hrana.
        #1;
        if (tx !== 1'b0) @(negedge tx);
        forever begin
            #(BIT * 0.5);
            if (tx !== 1'b0) begin
                $display("GLITCH %0t", $time);
            end else begin
                for (k = 0; k < 8; k = k + 1) begin
                    #(BIT);
                    b[k] = tx;
                end
                #(BIT);
                stop_ok = (tx === 1'b1);
                $display("RX %0t %h %0d", $time, b, stop_ok);
            end
            wait (tx === 1'b1);
            @(negedge tx);
        end
    end
endmodule
