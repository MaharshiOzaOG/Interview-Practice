// Lab A03 testbench. You don't need to edit this file.
module tb;
  logic clk = 0, arst_n = 0, rst_n_sync;
  reset_sync dut (.clk, .arst_n, .rst_n_sync);

  always #5 clk = ~clk;                       // rising edges at 5, 15, 25, ...
  initial begin $dumpfile("wave.vcd"); $dumpvars(0, tb); end

  int errors = 0;
  task automatic check(input logic got, exp, input string what);
    if (got === exp) $display("  ok    %s", what);
    else begin $display("  FAIL  %s   (got %b, expected %b)", what, got, exp); errors++; end
  endtask

  initial begin
    #12;
    $display("-- In reset");
    check(rst_n_sync, 0, "output is 0 while arst_n is 0");

    $display("-- Release arst_n in the middle of a cycle");
    arst_n = 1; #1;
    check(rst_n_sync, 0, "output still 0 right after release");
    @(posedge clk); #1;
    check(rst_n_sync, 0, "still 0 after 1 clock edge");
    @(posedge clk); #1;
    check(rst_n_sync, 1, "goes 1 after 2 clock edges (lined up with the clock)");

    $display("-- Assert arst_n in the middle of a cycle");
    #2 arst_n = 0; #1;
    check(rst_n_sync, 0, "output goes 0 immediately, no clock needed");

    $display("");
    if (errors == 0) $display("ALL TESTS PASSED");
    else             $display("NOT PASSING YET (%0d failed checks) - fix the next TODO and run again", errors);
    $finish;
  end
endmodule
