// Lab B02 · SOLUTION
module mul_iso (input  logic        clk, rst_n, mul_en,
                input  logic [15:0] a, b,
                output logic [31:0] p);
  logic [15:0] a_hold, b_hold;
  logic [31:0] product;
  logic        en_q;

  // Step 1: inputs only move when we really need a product
  always_ff @(posedge clk)
    if (mul_en) begin
      a_hold <= a;
      b_hold <= b;
    end

  // Step 2: the (big) multiplier
  assign product = a_hold * b_hold;

  // Step 3: result is ready one cycle after the operands were captured
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) en_q <= 1'b0;
    else        en_q <= mul_en;

  always_ff @(posedge clk)
    if (en_q) p <= product;
endmodule
