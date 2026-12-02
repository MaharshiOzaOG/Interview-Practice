// Lab A05 · SOLUTION
module level_cross (input  logic clk_b, rst_n,
                    input  logic lvl_a,
                    output logic lvl_b,
                    output logic rise_b);
  logic meta;
  logic lvl_b_q;

  // Steps 1 + 2: three flops in a row on clk_b
  always_ff @(posedge clk_b or negedge rst_n)
    if (!rst_n) begin
      meta    <= 1'b0;
      lvl_b   <= 1'b0;
      lvl_b_q <= 1'b0;
    end else begin
      meta    <= lvl_a;      // may go metastable
      lvl_b   <= meta;       // settled: safe to use
      lvl_b_q <= lvl_b;      // last cycle's value
    end

  // Step 3: "1 now, 0 before"
  assign rise_b = lvl_b & ~lvl_b_q;
endmodule
