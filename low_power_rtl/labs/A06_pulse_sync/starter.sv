// Lab A06 · YOUR CODE.  Run: ./run.sh A06
module pulse_sync (input  logic clk_a, clk_b, rst_n,
                   input  logic pulse_a,     // 1-cycle pulse in fast domain A
                   output logic pulse_b);    // 1-cycle pulse in slow domain B
  logic tog_a;          // domain A: flips on every pulse
  logic s1, s2, s3;     // domain B: sync + delay

  // Step 1: toggle flop on clk_a
  // TODO

  // Step 2: s1 <= tog_a; s2 <= s1; s3 <= s2;  on clk_b
  // TODO

  // Step 3: pulse_b = s2 XOR s3
  // TODO
endmodule
