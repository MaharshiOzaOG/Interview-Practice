// Lab A05 testbench. You don't need to edit this file.
module tb;
  logic clk_a = 0, clk_b = 0, rst_n = 0;
  logic lvl_a = 0, lvl_b, rise_b;

  level_cross dut (.clk_b, .rst_n, .lvl_a, .lvl_b, .rise_b);

  always #5   clk_a = ~clk_a;     // domain A: 10 ns
  always #3.5 clk_b = ~clk_b;     // domain B: 7 ns, unrelated
  initial begin $dumpfile("wave.vcd"); $dumpvars(0, tb); end

  int sent = 0, seen = 0, errors = 0;
  logic rise_b_last = 0;

  // Domain B: count pulses, and check each is exactly 1 cycle wide
  always @(posedge clk_b) begin
    if (rise_b) begin
      seen++;
      if (seen <= 3) $display("  B: rise_b pulse        (pulse #%0d)  t=%0t", seen, $time);
    end
    if (rise_b && rise_b_last) begin $display("  FAIL  pulse longer than 1 cycle"); errors++; end
    rise_b_last <= rise_b;
  end

  initial begin
    repeat (3) @(posedge clk_a);
    rst_n = 1;
    for (int i = 0; i < 10; i++) begin
      @(posedge clk_a) lvl_a <= 1;               // driven from a domain-A flop
      sent++;
      if (sent <= 3) $display("  A: lvl_a rose          (rise #%0d)   t=%0t", sent, $time);
      repeat (3 + $urandom % 3) @(posedge clk_a);
      lvl_a <= 0;
      repeat (3 + $urandom % 3) @(posedge clk_a);
    end
    repeat (10) @(posedge clk_b);
    $display("  ...");
    $display("  rises sent = %0d, pulses seen in B = %0d", sent, seen);
    if (seen != sent) begin $display("  FAIL  counts differ"); errors++; end

    $display("");
    if (errors == 0) $display("ALL TESTS PASSED");
    else             $display("NOT PASSING YET (%0d failed checks) - fix the next TODO and run again", errors);
    $finish;
  end
endmodule
