// "Hello, world!" po UARTu bez jedine logicke bunky (ICESTORM_LC = 0).
// iCESugar (iCE40UP5K-SG48), clk 12 MHz z iCELinku, TX 115200 8N1.
// Vsechno dela pet SB_RAM40_4K (256x16) jako stavove automaty; obsah viz gen_rom.py.
//
// Konstanty:
//  * Logicka 1: vstupni pin s pull-upem (pin 13 = FLASH_IO3/HOLD#, na desce 10k
//    pull-up). Sit se MUSI jmenovat $PACKER_VCC_NET: nextpnr-ice40 jinak vzdy
//    vlozi LC "$PACKER_VCC" (pack_constants: "Vcc cell always inserted"),
//    a pokud sit s timto jmenem uz existuje, pouzije ji a LC nevlozi.
//  * Logicka 0: kazda pamet ma bit RDATA[15] ve vsech slovech nulovy (a po startu
//    je registr nulovy) -> slouzi jako WE/WCLKE/MASK/WADDR/WDATA/RADDR[10:8].
//    Zadna konstanta 0 v netlistu = nextpnr nevlozi LC "$PACKER_GND".
`default_nettype none
module hello (
    input  wire clk,       // pin 35, 12 MHz z iCELinku (MCO)
    input  wire one_pin,   // pin 13, jen zdroj logicke 1 (pull-up)
    output wire tx         // pin 6 -> iCELink UART RX
);
`include "rom_init.vh"

    wire \$PACKER_VCC_NET ;
    wire one = \$PACKER_VCC_NET ;

    SB_IO #(.PIN_TYPE(6'b0000_01), .PULLUP(1'b1)) io_one (
        .PACKAGE_PIN(one_pin), .D_IN_0(\$PACKER_VCC_NET ));

    wire [15:0] d, p1, p2, e, m;

    wire tick   = d[8];
    wire carry  = p1[8];
    wire trig   = p2[8];
    wire en     = e[0];
    wire parked = m[9];
    wire ntx    = m[8];   // v pameti je ulozeny invertovany TX

    // TX: registrovany INVERTOVANY vystup IO bunky (PIN_TYPE[5:2] = 0111,
    // PIN_OUTPUT_REGISTERED_INVERTED). Registr v IO bunce neni LC. Po startu
    // je registr i RDATA nulovy -> na pinu je 1 = klid linky, zadny break.
    SB_IO #(.PIN_TYPE(6'b0111_01)) io_tx (
        .PACKAGE_PIN(tx), .OUTPUT_CLK(clk), .D_OUT_0(ntx));

    // Kazda RAM: RADDR[7:0] = vlastni RDATA[7:0] (stav), zapisovy port trvale
    // vypnut nulou z vlastniho bitu RDATA[15] (ve vsech slovech 0).
    wire z_d = d[15], z_p1 = p1[15], z_p2 = p2[15], z_e = e[15], z_m = m[15];

    // D: delic 12 MHz / 104, tick jednou za cyklus
    SB_RAM40_4K #(.READ_MODE(0), .WRITE_MODE(0), `D_INITS) ram_d (
        .RDATA(d), .RCLK(clk), .RCLKE(one), .RE(one),
        .RADDR({z_d, z_d, z_d, d[7:0]}),
        .WCLK(clk), .WCLKE(z_d), .WE(z_d), .WADDR({11{z_d}}),
        .WDATA({16{z_d}}), .MASK({16{z_d}}));

    // P1: predelicka, krok na tick
    SB_RAM40_4K #(.READ_MODE(0), .WRITE_MODE(0), `P1_INITS) ram_p1 (
        .RDATA(p1), .RCLK(clk), .RCLKE(tick), .RE(one),
        .RADDR({z_p1, z_p1, z_p1, p1[7:0]}),
        .WCLK(clk), .WCLKE(z_p1), .WE(z_p1), .WADDR({11{z_p1}}),
        .WDATA({16{z_p1}}), .MASK({16{z_p1}}));

    // P2: pomaly citac, krok jen na tick v poslednim stavu P1
    //     (vnitrni RE & RCLKE pameti = hradlo AND zadarmo)
    SB_RAM40_4K #(.READ_MODE(0), .WRITE_MODE(0), `P2_INITS) ram_p2 (
        .RDATA(p2), .RCLK(clk), .RCLKE(tick), .RE(carry),
        .RADDR({z_p2, z_p2, z_p2, p2[7:0]}),
        .WCLK(clk), .WCLKE(z_p2), .WE(z_p2), .WADDR({11{z_p2}}),
        .WDATA({16{z_p2}}), .MASK({16{z_p2}}));

    // E: bezstavova tabulka (registrovany "LUT"), en = !parked | (trig & carry)
    SB_RAM40_4K #(.READ_MODE(0), .WRITE_MODE(0), `E_INITS) ram_e (
        .RDATA(e), .RCLK(clk), .RCLKE(one), .RE(one),
        .RADDR({z_e, z_e, z_e, z_e, z_e, z_e, z_e, z_e, carry, trig, parked}),
        .WCLK(clk), .WCLKE(z_e), .WE(z_e), .WADDR({11{z_e}}),
        .WDATA({16{z_e}}), .MASK({16{z_e}}));

    // M: zprava, krok na tick & en, NOT TX = bit 8, parked = bit 9
    SB_RAM40_4K #(.READ_MODE(0), .WRITE_MODE(0), `M_INITS) ram_m (
        .RDATA(m), .RCLK(clk), .RCLKE(tick), .RE(en),
        .RADDR({z_m, z_m, z_m, m[7:0]}),
        .WCLK(clk), .WCLKE(z_m), .WE(z_m), .WADDR({11{z_m}}),
        .WDATA({16{z_m}}), .MASK({16{z_m}}));
endmodule
