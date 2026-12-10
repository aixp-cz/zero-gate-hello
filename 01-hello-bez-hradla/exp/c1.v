module top(input clk, output tx);
  wire [15:0] rd;
  SB_RAM40_4K #(.READ_MODE(0),.WRITE_MODE(0),
    .INIT_0(256'h000f000e000d000c000b000a0009000800070006000500040003000200010001)) r (
    .RDATA(rd), .RCLK(clk), .RCLKE(1'b1), .RE(1'b1), .RADDR({3'b000, rd[7:0]}),
    .WCLK(1'b0), .WCLKE(1'b0), .WE(1'b0), .WADDR(11'd0), .MASK(16'd0), .WDATA(16'd0));
  assign tx = rd[3];
endmodule
