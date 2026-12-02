// Lab B03 · YOUR CODE.  Run: ./run.sh B03
// Keep the names d1, d2, v1, v2: the testbench measures them.
module pipe_gated (input  logic        clk, rst_n, vin,
                   input  logic [31:0] din,
                   output logic        vout,
                   output logic [31:0] dout);
  logic [31:0] d1, d2;
  logic        v1, v2;

  // Step 1: valid pipeline (with reset)
  // TODO

  // Step 2: stage 1 data, only if vin
  // TODO

  // Step 3: stage 2 (if v1) and stage 3 (if v2)
  // TODO
endmodule
