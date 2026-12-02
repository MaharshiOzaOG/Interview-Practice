// Lab B02 testbench. You don't need to edit this file.

// "Before" version: multiplier inputs wired straight to the busy buses.
module mul_plain (input  logic        clk, mul_en,
                  input  logic [15:0] a, b,
                  output logic [31:0] p);
  logic [15:0] a_hold, b_hold;
  logic [31:0] product;
  assign a_hold  = a;
  assign b_hold  = b;
  assign product = a_hold * b_hold;
  always_ff @(posedge clk) if (mul_en) p <= product;
endmodule

module tb;
  logic clk = 0, rst_n = 0, mul_en = 0;
  logic [15:0] a = 0, b = 0;
  logic [31:0] p_plain, p_iso;

  mul_plain PLAIN (.clk, .mul_en, .a, .b, .p(p_plain));
  mul_iso   ISO   (.clk, .rst_n, .mul_en, .a, .b, .p(p_iso));

  always #5 clk = ~clk;
  initial begin $dumpfile("wave.vcd"); $dumpvars(0, tb); end

  function automatic int bits_changed(input logic [63:0] now, old);
    bits_changed = 0;
    for (int k = 0; k < 64; k++) if (now[k] !== old[k]) bits_changed++;
  endfunction

  // all multiplier nets of each version, side by side
  logic [63:0] nets_plain, nets_iso;
  assign nets_plain = {PLAIN.a_hold, PLAIN.b_hold, PLAIN.product};
  assign nets_iso   = {ISO.a_hold,   ISO.b_hold,   ISO.product};

  int errors = 0, uses = 0, tog_plain = 0, tog_iso = 0;
  localparam int CYCLES = 2000;

  initial begin
    logic [63:0] old_plain, old_iso;
    logic [31:0] exp1, exp2;      // expected product, 1 and 2 cycles ago
    logic        en1, en2;
    en1 = 0; en2 = 0;
    @(negedge clk) rst_n = 1;
    @(negedge clk);
    old_plain = nets_plain; old_iso = nets_iso;
    for (int c = 0; c < CYCLES; c++) begin
      // new inputs every cycle; multiplier needed 10% of the time
      exp2 = exp1; en2 = en1;
      a = $urandom; b = $urandom; mul_en = ($urandom % 10 == 0);
      exp1 = a * b; en1 = mul_en;
      if (mul_en) uses++;
      @(negedge clk);
      tog_plain += bits_changed(nets_plain, old_plain);
      tog_iso   += bits_changed(nets_iso,   old_iso);
      old_plain = nets_plain; old_iso = nets_iso;
      // functional checks (plain: 1 cycle latency, isolated: 2)
      if (en1 && p_plain !== exp1) begin errors++; $display("  FAIL  plain product wrong"); end
      if (en2 && p_iso   !== exp2) begin errors++; if (errors < 5) $display("  FAIL  your product wrong: got %h, expected %h", p_iso, exp2); end
    end

    $display("  cycles: %0d, multiplier really needed: %0d times", CYCLES, uses);
    $display("  toggles on multiplier inputs + output:");
    $display("    before (plain)  : %6d", tog_plain);
    $display("    yours (isolated): %6d   (%0d%% of plain)", tog_iso, 100*tog_iso/tog_plain);
    if (tog_iso * 4 > tog_plain) begin $display("  FAIL  expected a much bigger saving"); errors++; end

    $display("");
    if (errors == 0) $display("ALL TESTS PASSED");
    else             $display("NOT PASSING YET (%0d failed checks) - fix the next TODO and run again", errors);
    $finish;
  end
endmodule
