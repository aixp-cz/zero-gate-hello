// Obal pro RTL simulaci (hello.v + cells_sim.v) se stejnym rozhranim jako post-PnR "chip".
module chip (input clk, input one_pin, output tx);
    hello h (.clk(clk), .one_pin(one_pin), .tx(tx));
endmodule
