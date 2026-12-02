// Lab A04 · YOUR CODE.  Run: ./run.sh A04

// Step 1: everything in one cycle
module add4_1stage (input  logic clk,
                    input  logic [7:0] a, b, c, d,
                    output logic [9:0] y);
  // TODO
endmodule

// Steps 2-4: two stages + valid bit
module add4_2stage (input  logic clk, rst_n, valid_in,
                    input  logic [7:0] a, b, c, d,
                    output logic valid_out,
                    output logic [9:0] y);
  logic [8:0] s_ab, s_cd;   // stage-1 results
  logic       v1;           // valid for stage 1

  // Step 2: stage 1 registers
  // TODO

  // Step 3: stage 2 register
  // TODO

  // Step 4: valid pipeline (with reset)
  // TODO
endmodule
