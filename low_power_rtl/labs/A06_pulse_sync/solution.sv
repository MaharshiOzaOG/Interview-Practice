// Lab A06 · SOLUTION
module pulse_sync (input  logic clk_a, clk_b, rst_n,
                   input  logic pulse_a,
                   output logic pulse_b);
  logic tog_a;
  logic s1, s2, s3;

  // Domain A: pulse → level change
  always_ff @(posedge clk_a or negedge rst_n)
    if (!rst_n)       tog_a <= 1'b0;
    else if (pulse_a) tog_a <= ~tog_a;

  // Domain B: synchronize the level (s1, s2) and keep last value (s3)
  always_ff @(posedge clk_b or negedge rst_n)
    if (!rst_n) begin
      s1 <= 1'b0;  s2 <= 1'b0;  s3 <= 1'b0;
    end else begin
      s1 <= tog_a;
      s2 <= s1;
      s3 <= s2;
    end

  // Level changed → one pulse
  assign pulse_b = s2 ^ s3;
endmodule
