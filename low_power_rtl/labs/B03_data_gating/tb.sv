// Lab B03 testbench. You don't need to edit this file.

// "Before" version: data loads every cycle.
module pipe_free (input  logic        clk, rst_n, vin,
                  input  logic [31:0] din,
                  output logic        vout,
                  output logic [31:0] dout);
  logic [31:0] d1, d2;
  logic        v1, v2;
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) begin v1 <= 1'b0; v2 <= 1'b0; vout <= 1'b0; end
    else        begin v1 <= vin;  v2 <= v1;   vout <= v2;   end
  always_ff @(posedge clk) begin
    d1   <= din + 32'd1;
    d2   <= d1  + 32'd2;
    dout <= d2  + 32'd3;
  end
endmodule

module tb;
  logic clk = 0, rst_n = 0, vin = 0;
  logic [31:0] din = 0, out_free, out_gated;
  logic vout_free, vout_gated;

  pipe_free  FREE  (.clk, .rst_n, .vin, .din, .vout(vout_free),  .dout(out_free));
  pipe_gated GATED (.clk, .rst_n, .vin, .din, .vout(vout_gated), .dout(out_gated));

  always #5 clk = ~clk;
  initial begin $dumpfile("wave.vcd"); $dumpvars(0, tb); end

  function automatic int bits_changed(input logic [95:0] now, old);
    bits_changed = 0;
    for (int k = 0; k < 96; k++) if (now[k] !== old[k]) bits_changed++;
  endfunction

  logic [95:0] flops_free, flops_gated;
  assign flops_free  = {FREE.d1,  FREE.d2,  out_free};
  assign flops_gated = {GATED.d1, GATED.d2, out_gated};

  int errors = 0, compared = 0, tog_free = 0, tog_gated = 0, clk_free = 0, clk_gated = 0;
  localparam int CYCLES = 2000;

  // Flops that would see a clock edge: free = all 96; gated = 32 per stage that loads
  always @(posedge clk) if (rst_n) begin
    clk_free  += 96;
    clk_gated += 32 * (vin + GATED.v1 + GATED.v2);
  end

  initial begin
    logic [95:0] old_free, old_gated;
    @(negedge clk) rst_n = 1;
    old_free = flops_free; old_gated = flops_gated;
    for (int c = 0; c < CYCLES; c++) begin
      din = $urandom;                     // garbage unless vin = 1
      vin = ($urandom % 4 == 0);          // valid 25% of the time
      @(negedge clk);
      tog_free  += bits_changed(flops_free,  old_free);
      tog_gated += bits_changed(flops_gated, old_gated);
      old_free = flops_free; old_gated = flops_gated;
      if (vout_free !== vout_gated) begin errors++; $display("  FAIL  vout differs"); end
      if (vout_free) begin
        compared++;
        if (out_free !== out_gated) begin errors++; if (errors < 5) $display("  FAIL  dout %h, expected %h", out_gated, out_free); end
      end
    end

    $display("  cycles: %0d, valid outputs compared: %0d", CYCLES, compared);
    $display("                         before    yours");
    $display("  data-flop toggles  : %8d %8d   (%0d%%)", tog_free, tog_gated, 100*tog_gated/tog_free);
    $display("  flops clocked      : %8d %8d   (%0d%%)   <- if each stage gets a clock gate",
             clk_free, clk_gated, 100*clk_gated/clk_free);
    if (tog_gated * 2 > tog_free) begin $display("  FAIL  expected a bigger saving"); errors++; end

    $display("");
    if (errors == 0) $display("ALL TESTS PASSED");
    else             $display("NOT PASSING YET (%0d failed checks) - fix the next TODO and run again", errors);
    $finish;
  end
endmodule
