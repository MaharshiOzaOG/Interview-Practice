// Lab A03 · SOLUTION
module reset_sync (input  logic clk, arst_n,
                   output logic rst_n_sync);
  logic ff1, ff2;

  always_ff @(posedge clk or negedge arst_n)
    if (!arst_n) begin
      ff1 <= 1'b0;          // enter reset: immediately
      ff2 <= 1'b0;
    end else begin
      ff1 <= 1'b1;          // leave reset: a 1 walks in...
      ff2 <= ff1;           // ...and reaches the output 2 edges later
    end

  assign rst_n_sync = ff2;
endmodule
