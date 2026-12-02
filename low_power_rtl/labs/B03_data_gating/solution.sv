// Lab B03 · SOLUTION
module pipe_gated (input  logic        clk, rst_n, vin,
                   input  logic [31:0] din,
                   output logic        vout,
                   output logic [31:0] dout);
  logic [31:0] d1, d2;
  logic        v1, v2;

  // Step 1: valid bits always move (they're tiny), with reset
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) begin v1 <= 1'b0; v2 <= 1'b0; vout <= 1'b0; end
    else        begin v1 <= vin;  v2 <= v1;   vout <= v2;   end

  // Steps 2-3: data moves only when it is valid (no reset needed)
  always_ff @(posedge clk) if (vin) d1   <= din + 32'd1;
  always_ff @(posedge clk) if (v1)  d2   <= d1  + 32'd2;
  always_ff @(posedge clk) if (v2)  dout <= d2  + 32'd3;
endmodule
