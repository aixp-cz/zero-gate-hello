// Testbench nad post-PnR netlistem citace (icebox_vlog) + cells_sim.v.
// cas v ps. UART prijimac 115200 8N1 (nominalni) -> "RX <t_ps> <hex> <stop_ok>".
// Plusargy: +ms=T delka; +start=NNNN predvolba citace (RDATA cislicovych RAM);
//           +rand=S start z nahodnych vystupnich registru vsech 15 RAM;
//           +upset_ms=T v case T prepise registry vsech RAM nahodne (seed z +rand).
// map.vh (generuje map_rams.py) definuje RAM_<jmeno> -> ram40_X_Y.
`include "map.vh"
`timescale 1ns/1ps
module tb;
    reg clk = 0;
    always #41.6667 clk = ~clk;
    wire tx, led;
    wire one_pin;
    assign (weak1, weak0) one_pin = 1'b1;
    chip dut (.clk(clk), .one_pin(one_pin), .tx(tx), .led(led));

    integer seed, ms, st, dg;
    real upset_ms;
    task rnd_all;
        begin
            dut.`RAM_D.RDATA_I = $random(seed);  dut.`RAM_P1.RDATA_I = $random(seed);
            dut.`RAM_P2.RDATA_I = $random(seed); dut.`RAM_E.RDATA_I = $random(seed);
            dut.`RAM_M.RDATA_I = $random(seed);  dut.`RAM_X.RDATA_I = $random(seed);
            dut.`RAM_F.RDATA_I = $random(seed);
            dut.`RAM_C0.RDATA_I = $random(seed); dut.`RAM_C1.RDATA_I = $random(seed);
            dut.`RAM_C2.RDATA_I = $random(seed); dut.`RAM_C3.RDATA_I = $random(seed);
            dut.`RAM_S0.RDATA_I = $random(seed); dut.`RAM_S1.RDATA_I = $random(seed);
            dut.`RAM_S2.RDATA_I = $random(seed); dut.`RAM_S3.RDATA_I = $random(seed);
        end
    endtask
    task zero_all;
        begin
            dut.`RAM_D.RDATA_I = 0; dut.`RAM_P1.RDATA_I = 0; dut.`RAM_P2.RDATA_I = 0;
            dut.`RAM_E.RDATA_I = 0; dut.`RAM_M.RDATA_I = 0; dut.`RAM_X.RDATA_I = 0;
            dut.`RAM_F.RDATA_I = 0; dut.`RAM_C0.RDATA_I = 0; dut.`RAM_C1.RDATA_I = 0;
            dut.`RAM_C2.RDATA_I = 0; dut.`RAM_C3.RDATA_I = 0; dut.`RAM_S0.RDATA_I = 0;
            dut.`RAM_S1.RDATA_I = 0; dut.`RAM_S2.RDATA_I = 0; dut.`RAM_S3.RDATA_I = 0;
        end
    endtask
    function [15:0] cw(input integer v, input integer k);
        cw = v | ((v == 9) << 8) | ((v & 1) << 9) | (k << 10);  // [11:10] jen v id
    endfunction
    initial begin
        if (!$value$plusargs("ms=%d", ms)) ms = 30;
        dut.`TXREG = 1'b0;
        seed = 0; rnd_all; zero_all;   // po konfiguraci: vystupni registry RAM = 0
        if ($value$plusargs("start=%d", st)) begin
            dut.`RAM_C0.RDATA_I = cw(st % 10, 0);
            dut.`RAM_C1.RDATA_I = cw((st / 10) % 10, 1);
            dut.`RAM_C2.RDATA_I = cw((st / 100) % 10, 2);
            dut.`RAM_C3.RDATA_I = cw((st / 1000) % 10, 3);
            $display("INFO predvolba %0d", st);
        end
        if ($value$plusargs("rand=%d", seed)) begin
            rnd_all;
            dut.`TXREG = $random(seed);
            $display("INFO nahodny start, M=%h C0=%h C1=%h C2=%h C3=%h", dut.`RAM_M.RDATA_I,
                dut.`RAM_C0.RDATA_I, dut.`RAM_C1.RDATA_I, dut.`RAM_C2.RDATA_I, dut.`RAM_C3.RDATA_I);
        end
        if ($value$plusargs("upset_ms=%f", upset_ms)) begin
            if (!$value$plusargs("rand=%d", seed)) seed = 1;
            #(upset_ms * 1e6);
            @(negedge clk);
            rnd_all;
            $display("INFO %0t upset", $time);
        end
    end

    // nuly po startu: force RDATA_I=0 na N taktu (+zeros=N vsechny, +zerosrand=S kazda RAM 0..400), pak release
    integer nz [0:14]; integer zn, zs, zi;
    initial begin
        for (zi = 0; zi < 15; zi = zi + 1) nz[zi] = 0;
        if ($value$plusargs("zeros=%d", zn)) begin
            for (zi = 0; zi < 15; zi = zi + 1) nz[zi] = zn;
        end else if ($value$plusargs("zerosrand=%d", zs)) begin
            for (zi = 0; zi < 15; zi = zi + 1) nz[zi] = {$random(zs)} % 401;
        end
        $display("INFO nuly po startu [takty] D=%0d P1=%0d P2=%0d E=%0d M=%0d X=%0d F=%0d C0..3=%0d,%0d,%0d,%0d S0..3=%0d,%0d,%0d,%0d",
            nz[0],nz[1],nz[2],nz[3],nz[4],nz[5],nz[6],nz[7],nz[8],nz[9],nz[10],nz[11],nz[12],nz[13],nz[14]);
    end
`define ZERO_FOR(INST, I) \
    initial begin \
        #1; if (nz[I] > 0) begin force dut.INST.RDATA_I = 16'h0000; \
        repeat (nz[I]) @(posedge clk); #1 release dut.INST.RDATA_I; end end
    `ZERO_FOR(`RAM_D, 0)
    `ZERO_FOR(`RAM_P1, 1)
    `ZERO_FOR(`RAM_P2, 2)
    `ZERO_FOR(`RAM_E, 3)
    `ZERO_FOR(`RAM_M, 4)
    `ZERO_FOR(`RAM_X, 5)
    `ZERO_FOR(`RAM_F, 6)
    `ZERO_FOR(`RAM_C0, 7)
    `ZERO_FOR(`RAM_C1, 8)
    `ZERO_FOR(`RAM_C2, 9)
    `ZERO_FOR(`RAM_C3, 10)
    `ZERO_FOR(`RAM_S0, 11)
    `ZERO_FOR(`RAM_S1, 12)
    `ZERO_FOR(`RAM_S2, 13)
    `ZERO_FOR(`RAM_S3, 14)
    // sonda ucinnosti (+probe): RDATA_I D/M/C0 v danych taktech a cas prvni sestupne hrany TX
    integer pc; reg first_tx;
    initial begin first_tx = 0; pc = 0; end
    always @(posedge clk) if ($test$plusargs("probe")) begin
        pc = pc + 1;
        if (pc==25 || pc==40 || pc==55 || pc==205 || pc==425)
            $display("PROBE clk=%0d D=%h M=%h C0=%h", pc, dut.`RAM_D.RDATA_I, dut.`RAM_M.RDATA_I, dut.`RAM_C0.RDATA_I);
    end
    always @(negedge tx) if (!first_tx) begin first_tx = 1; $display("FIRSTTX %0t", $time); end
    initial begin
        #1; #(ms * 1.0e6);
        $display("END %0t", $time);
        $finish;
    end
    always @(led) $display("LED %0t %b", $time, led);
    localparam real BIT = 1.0e9 / 115200.0;
    reg [7:0] b; reg stop_ok; integer k;
    initial begin
        #1;
        if (tx !== 1'b0) @(negedge tx);
        forever begin
            #(BIT * 0.5);
            if (tx !== 1'b0) $display("GLITCH %0t", $time);
            else begin
                for (k = 0; k < 8; k = k + 1) begin #(BIT); b[k] = tx; end
                #(BIT); stop_ok = (tx === 1'b1);
                $display("RX %0t %h %0d", $time, b, stop_ok);
            end
            wait (tx === 1'b1);
            @(negedge tx);
        end
    end
endmodule
