module top(input clk, input one_pin, output tx);
  wire \$PACKER_VCC_NET ;
  wire \$PACKER_GND_NET ;
  wire g = \$PACKER_GND_NET ;
  SB_IO #(.PIN_TYPE(6'b000001), .PULLUP(1'b1)) io_one (.PACKAGE_PIN(one_pin), .D_IN_0(\$PACKER_VCC_NET ));
  wire [15:0] rd;
  SB_RAM40_4K #(.READ_MODE(0),.WRITE_MODE(0),
    .INIT_0(256'h000f000e000d000c000b000a0009000800070006000500040003000200010001)) r (
    .RDATA(rd), .RCLK(clk), .RCLKE(\$PACKER_VCC_NET ), .RE(\$PACKER_VCC_NET ), .RADDR({g,g,g, rd[7:0]}),
    .WCLK(g), .WCLKE(g), .WE(g), .WADDR({11{g}}), .WDATA({16{g}}), .MASK({16{g}}));
  assign tx = rd[3];
endmodule
