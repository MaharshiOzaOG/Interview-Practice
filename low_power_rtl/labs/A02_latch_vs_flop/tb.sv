// Lab A02 testbench. You don't need to edit this file.

// The original buggy mux, kept here so you can watch it misbehave.
module mux_buggy (input logic [1:0] sel, input logic a, b, output logic y);
  always @* begin
    if      (sel == 2'd0) y = a;
    else if (sel == 2'd1) y = b;
  end
endmodule

module tb;
  logic clk = 0, d = 0;
  logic q_latch, q_flop;
  logic [1:0] sel = 0;
  logic a = 1, b = 0, y_bug, y_fix;

  d_latch   L  (.en(clk), .d, .q(q_latch));    // latch is open while clk = 1
  d_flop    F  (.clk, .d, .q(q_flop));
  mux_buggy MB (.sel, .a, .b, .y(y_bug));
  mux_fixed MF (.sel, .a, .b, .y(y_fix));

  initial begin $dumpfile("wave.vcd"); $dumpvars(0, tb); end

  int errors = 0;
  task automatic check(input logic got, exp, input string what);
    if (got === exp) $display("  ok    %s", what);
    else begin $display("  FAIL  %s   (got %b, expected %b)", what, got, exp); errors++; end
  endtask

  initial begin
    $display("-- Part 1: d=1, then clock rises");
    d = 1; #10 clk = 1; #1;
    check(q_latch, 1, "latch passes d while clk is high");
    check(q_flop , 1, "flop captures d at the rising edge");

    $display("-- d changes to 0 while clk is STILL high");
    d = 0; #1;
    check(q_latch, 0, "latch follows d immediately (transparent)");
    check(q_flop , 1, "flop ignores d between edges");

    $display("-- clk goes low, then d changes to 1");
    #8 clk = 0; #1 d = 1; #1;
    check(q_latch, 0, "latch holds while clk is low");

    $display("-- Part 2: the mux");
    sel = 1; #1; sel = 0; #1;           // y = a = 1
    sel = 2; #1;                        // not covered by the buggy if/else-if
    $display("  buggy mux with sel=2 outputs %b → it REMEMBERED the old value (latch!)", y_bug);
    check(y_fix, 0, "fixed mux gives 0 for sel=2");
    sel = 1; #1;
    check(y_fix, 0, "fixed mux sel=1 gives b=0");
    sel = 3; #1;
    check(y_fix, 0, "fixed mux gives 0 for sel=3");
    sel = 0; #1;
    check(y_fix, 1, "fixed mux sel=0 gives a=1");

    $display("");
    if (errors == 0) $display("ALL TESTS PASSED");
    else             $display("NOT PASSING YET (%0d failed checks) - fix the next TODO and run again", errors);
    $finish;
  end
endmodule
