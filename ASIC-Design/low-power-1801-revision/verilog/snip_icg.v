// Clock gate = latch + AND. The latch passes en only while clk is low,
// so en can never change halfway through a high clock pulse: no glitch.
module icg (input clk, en, output gclk);
  reg en_l;
  always @* if (!clk) en_l = en;   // transparent while clk = 0
  assign gclk = clk & en_l;
endmodule
