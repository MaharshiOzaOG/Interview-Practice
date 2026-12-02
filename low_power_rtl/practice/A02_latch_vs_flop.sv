// =====================================================================
// A02 · Latch vs flop, and the "accidental latch" bug
// Notes: ../01_Logic_Basics_FF_Latch_Reset.md
// =====================================================================
// QUESTION
//   Part 1: Write a D-latch (transparent while en = 1, holds while en = 0)
//           and compare it with a D-flop on the same inputs.
//
//   Part 2: This 4:1 "mux" was written by a colleague:
//
//       always_comb begin
//         if      (sel == 2'd0) y = a;
//         else if (sel == 2'd1) y = b;
//       end
//
//     When sel = 2 or 3, y is not assigned → y must REMEMBER its old value
//     → the tool builds a LATCH. Fix it so y = 0 for sel = 2 and 3.
//     (mux_buggy is kept below so the testbench can show the bug.)
//
// VARIATIONS
//   V1. Fix it three ways: (a) final else, (b) default assignment at the
//       top of the block, (c) case with a default.
//   V2. A case statement that covers all 4 values of a 2-bit sel needs no
//       default for latches, but add one anyway: why? (X on sel in sim)
//   V3. A comb block that assigns TWO outputs, y1 in the if and y2 in the
//       else. Is there a latch? (yes, two of them!) Fix it.
//
// RUN
//   iverilog -g2012 -o sim A02_latch_vs_flop.sv && vvp sim
// =====================================================================

// ------------------------------ SOLUTION -----------------------------
module d_latch (input logic en, d, output logic q);
  always_latch
    if (en) q = d;          // transparent while en = 1
endmodule

module d_flop (input logic clk, d, output logic q);
  always_ff @(posedge clk) q <= d;   // only samples at the rising edge
endmodule

// The bug: kept here only so you can watch it hold an old value.
module mux_buggy (input logic [1:0] sel, input logic a, b, output logic y);
  always @* begin           // (always_comb would warn about the latch)
    if      (sel == 2'd0) y = a;
    else if (sel == 2'd1) y = b;
  end
endmodule

// Fix (b): default assignment first, then override. The cleanest style.
module mux_fixed (input logic [1:0] sel, input logic a, b, output logic y);
  always_comb begin
    y = 1'b0;               // every path now assigns y → no memory → no latch
    if      (sel == 2'd0) y = a;
    else if (sel == 2'd1) y = b;
  end
endmodule

// Fix (c): case with default
module mux_fixed_case (input logic [1:0] sel, input logic a, b, output logic y);
  always_comb
    case (sel)
      2'd0:    y = a;
      2'd1:    y = b;
      default: y = 1'b0;
    endcase
endmodule

// ------------------------------ TESTBENCH ----------------------------
module tb;
  logic clk = 0, en = 0, d = 0;
  logic q_latch, q_flop;
  logic [1:0] sel;
  logic a, b, y_bug, y_fix, y_case;
  int errors = 0;

  d_latch        L  (.en(clk), .d, .q(q_latch));   // latch enabled by clk HIGH
  d_flop         F  (.clk, .d, .q(q_flop));
  mux_buggy      MB (.sel, .a, .b, .y(y_bug));
  mux_fixed      MF (.sel, .a, .b, .y(y_fix));
  mux_fixed_case MC (.sel, .a, .b, .y(y_case));

  task automatic check(input logic got, exp, input string msg);
    if (got !== exp) begin
      $display("FAIL @%0t: %s got=%b exp=%b", $time, msg, got, exp);
      errors++;
    end
  endtask

  initial begin
    // ---------- Part 1: latch vs flop ----------
    // t=0..10 : clk low.  t=10 rising edge.  t=10..20 clk high.
    d = 1; #2;
    clk = 0; #8;                 // t=10
    clk = 1; #1;                 // rising edge, both capture d=1
    check(q_latch, 1, "latch passes d while clk high");
    check(q_flop , 1, "flop captures d at edge");
    d = 0; #1;                   // d changes WHILE clk is high (t=12)
    check(q_latch, 0, "latch is transparent: follows d immediately");
    check(q_flop , 1, "flop ignores d between edges");
    #8 clk = 0; #1;              // t=21, clk low → latch holds
    d = 1; #1;
    check(q_latch, 0, "latch holds while clk low");

    // ---------- Part 2: accidental latch ----------
    a = 1; b = 0;
    sel = 0; #1;
    check(y_bug, 1, "buggy mux sel=0");
    sel = 2; #1;                 // not covered by the if/else-if
    check(y_bug, 1, "buggy mux REMEMBERS old value (this is the latch!)");
    check(y_fix, 0, "fixed mux gives 0 for sel=2");
    check(y_case,0, "case mux gives 0 for sel=2");
    sel = 1; #1; sel = 3; #1;
    check(y_bug, 0, "buggy mux remembers b=0 now");
    check(y_fix, 0, "fixed mux sel=3");
    $display("  (buggy mux output depends on HISTORY → that is a latch)");

    if (errors == 0) $display("All tests passed");
    else             $display("FAILED: %0d errors", errors);
    $finish;
  end
endmodule
