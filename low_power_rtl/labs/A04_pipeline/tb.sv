// Lab A04 testbench. You don't need to edit this file.
module tb;
  logic clk = 0, rst_n = 0, valid_in = 0, valid_out;
  logic [7:0] a = 0, b = 0, c = 0, d = 0;
  logic [9:0] y1, y2;

  add4_1stage u1 (.clk, .a, .b, .c, .d, .y(y1));
  add4_2stage u2 (.clk, .rst_n, .valid_in, .a, .b, .c, .d, .valid_out, .y(y2));

  always #5 clk = ~clk;
  initial begin $dumpfile("wave.vcd"); $dumpvars(0, tb); end

  int errors = 0;

  initial begin
    @(negedge clk) rst_n = 1;
    $display(" cycle | input n | 1-stage y | 2-stage valid y");
    for (int n = 1; n <= 10; n++) begin
      @(negedge clk);                       // apply inputs away from the edge
      a = n; b = n; c = n; d = n; valid_in = 1;
      @(posedge clk); #1;                   // let the edge happen
      if (valid_out) $display("  %3d  |  %3d    |   %4d    |    %b    %4d", n, n, y1, valid_out, y2);
      else           $display("  %3d  |  %3d    |   %4d    |    %b      -", n, n, y1, valid_out);
      if (y1 !== 4*n)                    begin $display("  FAIL  1-stage should be %0d", 4*n); errors++; end
      if (n >= 2 && valid_out !== 1)     begin $display("  FAIL  valid_out should be 1"); errors++; end
      if (n >= 2 && y2 !== 4*(n-1))      begin $display("  FAIL  2-stage should be %0d", 4*(n-1)); errors++; end
    end

    // random check
    for (int i = 0; i < 200; i++) begin
      logic [9:0] expect_now, expect_prev;
      @(negedge clk);
      expect_prev = a + b + c + d;
      a = $urandom; b = $urandom; c = $urandom; d = $urandom;
      expect_now = a + b + c + d;
      @(posedge clk); #1;
      if (y1 !== expect_now || y2 !== expect_prev) errors++;
    end
    $display("  (200 random inputs also checked)");

    $display("");
    if (errors == 0) $display("ALL TESTS PASSED");
    else             $display("NOT PASSING YET (%0d failed checks) - fix the next TODO and run again", errors);
    $finish;
  end
endmodule
