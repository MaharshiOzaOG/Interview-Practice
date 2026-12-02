// Lab B02 · YOUR CODE.  Run: ./run.sh B02
// Keep the signal names a_hold, b_hold, product: the testbench measures them.
module mul_iso (input  logic        clk, rst_n, mul_en,
                input  logic [15:0] a, b,
                output logic [31:0] p);
  logic [15:0] a_hold, b_hold;
  logic [31:0] product;
  logic        en_q;

  // Step 1: load a_hold / b_hold only when mul_en = 1
  // TODO

  // Step 2: product = a_hold * b_hold
  // TODO

  // Step 3: en_q <= mul_en (with reset);  if (en_q) p <= product;
  // TODO
endmodule
