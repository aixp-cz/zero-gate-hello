// Desitkovy citac 0000..9999 po UARTu bez jedine logicke bunky (ICESTORM_LC = 0).
// iCESugar (iCE40UP5K-SG48), clk 12 MHz, TX 115200 8N1, LED = nejnizsi bit citace.
// 15x SB_RAM40_4K 256x16; obsah a vyznam bitu viz gen_rom.py.
// Konstanty stejne jako ../hello.v: 1 = pull-up pin 13 jako sit $PACKER_VCC_NET,
// 0 = bit RDATA[15] kazde pameti (ve vsech slovech 0).
`default_nettype none
module citac (
    input  wire clk,       // pin 35
    input  wire one_pin,   // pin 13, pull-up
    output wire tx,        // pin 6
    output wire led        // pin 39 (RGB, aktivni v nule)
);
`include "rom_init.vh"

    wire \$PACKER_VCC_NET ;
    wire one = \$PACKER_VCC_NET ;
    SB_IO #(.PIN_TYPE(6'b0000_01), .PULLUP(1'b1)) io_one (
        .PACKAGE_PIN(one_pin), .D_IN_0(\$PACKER_VCC_NET ));

    wire [15:0] d, p1, p2, e, m, c0, c1, c2, c3, s0, s1, s2, s3, x, f;

`define RAM(NAME, INITS, Q, CE, RE_, ADDR) \
    SB_RAM40_4K #(.READ_MODE(0), .WRITE_MODE(0), INITS) NAME ( \
        .RDATA(Q), .RCLK(clk), .RCLKE(CE), .RE(RE_), \
        .RADDR({Q[15], Q[15], Q[15], ADDR}), \
        .WCLK(clk), .WCLKE(Q[15]), .WE(Q[15]), .WADDR({11{Q[15]}}), \
        .WDATA({16{Q[15]}}), .MASK({16{Q[15]}}));

    wire tick = d[8], carry = p1[8], trig = p2[8];
    wire en = e[0], go0 = e[1], go1 = e[2], go2 = e[3], go3 = e[4];
    wire parked = m[9];

    `RAM(ram_d,  `D_INITS,  d,  one,  one,   d[7:0])
    `RAM(ram_p1, `P1_INITS, p1, tick, one,   p1[7:0])
    `RAM(ram_p2, `P2_INITS, p2, tick, carry, p2[7:0])
    // E: bezstavova tabulka (vyssi adresove bity = 0 z vlastniho bitu 15)
    `RAM(ram_e,  `E_INITS,  e,  one,  one,
         {e[15], e[15], c2[8], c1[8], c0[8], parked, trig, carry})
    // cislice: cteni kazdy tick, go_k jako adresovy bit (drz / krok)
    `RAM(ram_c0, `C0_INITS, c0, tick, one, {c0[15], c0[15], c0[15], go0, c0[3:0]})
    `RAM(ram_c1, `C1_INITS, c1, tick, one, {c1[15], c1[15], c1[15], go1, c1[3:0]})
    `RAM(ram_c2, `C2_INITS, c2, tick, one, {c2[15], c2[15], c2[15], go2, c2[3:0]})
    `RAM(ram_c3, `C3_INITS, c3, tick, one, {c3[15], c3[15], c3[15], go3, c3[3:0]})
    // sekvencer radku
    `RAM(ram_m,  `M_INITS,  m,  tick, en,  m[7:0])
    // vyber bitu cislice: {pos, bitidx, digit}
    `RAM(ram_s0, `S0_INITS, s0, one, one, {m[12:11], m[14:13], c0[3:0]})
    `RAM(ram_s1, `S1_INITS, s1, one, one, {m[12:11], m[14:13], c1[3:0]})
    `RAM(ram_s2, `S2_INITS, s2, one, one, {m[12:11], m[14:13], c2[3:0]})
    `RAM(ram_s3, `S3_INITS, s3, one, one, {m[12:11], m[14:13], c3[3:0]})
    // zpozdeni fixni casti o 1 takt (aby sedela se S)
    `RAM(ram_x,  `X_INITS,  x,  one, one,
         {x[15], x[15], x[15], x[15], x[15], x[15], m[10], m[8]})
    // finalni NOT TX
    `RAM(ram_f,  `F_INITS,  f,  one, one,
         {f[15], f[15], x[1], x[0], s3[0], s2[0], s1[0], s0[0]})

    SB_IO #(.PIN_TYPE(6'b0111_01)) io_tx (
        .PACKAGE_PIN(tx), .OUTPUT_CLK(clk), .D_OUT_0(f[8]));
    // LED: neregistrovany vystup, sviti (0) pri sude hodnote jednotek
    SB_IO #(.PIN_TYPE(6'b0110_01)) io_led (
        .PACKAGE_PIN(led), .D_OUT_0(c0[9]));
endmodule
