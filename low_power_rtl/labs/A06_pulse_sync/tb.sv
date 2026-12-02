// Lab A06 testbench. You don't need to edit this file.

// The WRONG way, for comparison: just sync the pulse itself.
module naive_sync (input logic clk_b, rst_n, pulse_a, output logic pulse_b);
  logic s1, s2, s3;
  always_ff @(posedge clk_b or negedge rst_n)
    if (!rst_n) begin s1 <= 0; s2 <= 0; s3 <= 0; end
    else        begin s1 <= pulse_a; s2 <= s1; s3 <= s2; end
  assign pulse_b = s2 & ~s3;
endmodule

module tb;
  logic clk_a = 0, clk_b = 0, rst_n = 0, pulse_a = 0;
  logic pulse_b, naive_b;

  pulse_sync dut (.clk_a, .clk_b, .rst_n, .pulse_a, .pulse_b);
  naive_sync bad (.clk_b, .rst_n, .pulse_a, .pulse_b(naive_b));

  always #2 clk_a = ~clk_a;      // fast: 4 ns
  always #5 clk_b = ~clk_b;      // slow: 10 ns
  initial begin $dumpfile("wave.vcd"); $dumpvars(0, tb); end

  int sent = 0, seen = 0, seen_naive = 0, errors = 0;
  always @(posedge clk_b) begin
    if (pulse_b) seen++;
    if (naive_b) seen_naive++;
  end

  initial begin
    repeat (3) @(posedge clk_b);
    rst_n = 1;
    for (int i = 0; i < 20; i++) begin
      @(posedge clk_a) pulse_a <= 1;            // one fast cycle wide
      @(posedge clk_a) pulse_a <= 0;
      sent++;
      repeat (8 + $urandom % 6) @(posedge clk_a);   // ≥ 3 slow cycles apart
    end
    repeat (6) @(posedge clk_b);
    $display("  pulses sent          = %0d", sent);
    $display("  your pulse_sync saw  = %0d   (must be equal)", seen);
    $display("  naive 2-flop saw     = %0d   (misses pulses: that's the bug this lab fixes)", seen_naive);
    if (seen != sent) begin $display("  FAIL  pulse_sync lost or added pulses"); errors++; end

    $display("");
    if (errors == 0) $display("ALL TESTS PASSED");
    else             $display("NOT PASSING YET (%0d failed checks) - fix the next TODO and run again", errors);
    $finish;
  end
endmodule
