// Lab A01 testbench. You don't need to edit this file.
module tb;
  logic clk = 0, rst_n = 1, d = 0, en = 0;
  logic q_plain, q_sync, q_async, q_en;

  dff_plain       u1 (.clk, .d, .q(q_plain));
  dff_sync_reset  u2 (.clk, .rst_n, .d, .q(q_sync));
  dff_async_reset u3 (.clk, .rst_n, .d, .q(q_async));
  dff_enable      u4 (.clk, .rst_n, .en, .d, .q(q_en));

  always #5 clk = ~clk;                 // rising edges at t = 5, 15, 25, ...
  initial begin $dumpfile("wave.vcd"); $dumpvars(0, tb); end

  int errors = 0;
  task automatic check(input logic got, exp, input string what);
    if (got === exp) $display("  ok    %s", what);
    else begin $display("  FAIL  %s   (got %b, expected %b)", what, got, exp); errors++; end
  endtask

  initial begin
    $display("-- Load 1 into every flop");
    d = 1; en = 1;
    @(posedge clk); #1;
    check(q_plain, 1, "plain loads d");
    check(q_sync , 1, "sync loads d");
    check(q_async, 1, "async loads d");
    check(q_en   , 1, "enable loads d");

    $display("-- Pull reset low in the MIDDLE of a clock cycle (no edge)");
    #2 rst_n = 0; #1;
    check(q_async, 0, "async reset acts immediately");
    check(q_sync , 1, "sync reset has NOT acted yet (waits for an edge)");
    check(q_en   , 0, "enable flop has async reset too");

    $display("-- Next clock edge");
    @(posedge clk); #1;
    check(q_sync , 0, "sync reset acted at the edge");
    check(q_plain, 1, "plain flop ignores reset (it has none)");

    $display("-- Release reset, test the enable");
    rst_n = 1; d = 1; en = 0;
    @(posedge clk); #1;
    check(q_en, 0, "en=0: keeps old value 0");
    en = 1;
    @(posedge clk); #1;
    check(q_en, 1, "en=1: loads d");
    d = 0; en = 0;
    repeat (3) @(posedge clk); #1;
    check(q_en   , 1, "en=0 for 3 cycles: still holds 1");
    check(q_plain, 0, "plain follows d");

    $display("");
    if (errors == 0) $display("ALL TESTS PASSED");
    else             $display("NOT PASSING YET (%0d failed checks) - fix the next TODO and run again", errors);
    $finish;
  end
endmodule
