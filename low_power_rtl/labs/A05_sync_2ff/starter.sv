// Lab A05 · YOUR CODE.  Run: ./run.sh A05
module level_cross (input  logic clk_b, rst_n,
                    input  logic lvl_a,      // from domain A
                    output logic lvl_b,      // synchronized level
                    output logic rise_b);    // 1-cycle pulse on rising edge
  logic meta;      // first sync flop (may be metastable, use nowhere else)
  logic lvl_b_q;   // lvl_b delayed by one cycle

  // Step 1: two flops on clk_b with reset: meta <= lvl_a; lvl_b <= meta;
  // TODO

  // Step 2: lvl_b_q <= lvl_b
  // TODO

  // Step 3: edge detect
  // TODO
endmodule
