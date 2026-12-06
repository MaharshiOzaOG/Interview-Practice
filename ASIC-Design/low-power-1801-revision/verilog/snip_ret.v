// Retention register: main flops on VDD1 (switched)
// + a shadow latch on the always-on supply
module ret_reg #(parameter W = 4) (input clk, pwr_on, save, restore,
                                   input [W-1:0] d, output reg [W-1:0] q);
  reg [W-1:0] shadow;                          // always on: survives off
  always @(posedge save)    shadow <= q;       // 1. save: q -> shadow
  always @(negedge pwr_on)  q      <= 'bx;     // 2. power off: q is lost
  always @(posedge restore) q      <= shadow;  // 3. restore: shadow -> q
  always @(posedge clk) if (pwr_on) q <= d;    //    normal operation
endmodule
