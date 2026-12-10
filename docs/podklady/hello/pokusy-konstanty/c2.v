module top(input clk, output tx);
  wire [15:0] rd;
  SB_RAM40_4K #(.READ_MODE(0),.WRITE_MODE(0),
    .INIT_0(256'h000f000e000d000c000b000a0009000800070006000500040003000200010001)) r (
    .RDATA(rd), .RCLK(clk), .RADDR({3'b000, rd[7:0]}));
  assign tx = rd[3];
endmodule
