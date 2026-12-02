// =====================================================================
// A01 · Flip-flop variants: no reset, sync reset, async reset, enable
// Notes: ../01_Logic_Basics_FF_Latch_Reset.md
// =====================================================================
// QUESTION
//   Write four 1-bit flops:
//     1. dff_noreset    : q follows d on every rising clock edge
//     2. dff_sync_rst   : active-low reset, checked ONLY at the clock edge
//     3. dff_async_rst  : active-low reset, acts IMMEDIATELY (no clock needed)
//     4. dff_en         : async reset + enable (q holds its value when en = 0)
//
//   The testbench asserts reset in the MIDDLE of a clock cycle, so you
//   can see the difference between sync and async reset.
//
// VARIATIONS (try them after you pass)
//   V1. Make a flop that resets to 1 instead of 0 (a "set" flop).
//   V2. Make dff_en 8 bits wide using a parameter WIDTH.
//   V3. Sync reset + enable: which has priority? (reset must win: why?)
//
// RUN
//   iverilog -g2012 -o sim A01_flop_variants.sv && vvp sim
// =====================================================================

// ------------------------------ SOLUTION -----------------------------
module dff_noreset (input logic clk, d, output logic q);
  always_ff @(posedge clk)
    q <= d;
endmodule

module dff_sync_rst (input logic clk, rst_n, d, output logic q);
  // rst_n is NOT in the sensitivity list → only looked at on posedge clk
  always_ff @(posedge clk)
    if (!rst_n) q <= 1'b0;
    else        q <= d;
endmodule

module dff_async_rst (input logic clk, rst_n, d, output logic q);
  // negedge rst_n IS in the list → block wakes up the moment reset falls
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) q <= 1'b0;
    else        q <= d;
endmodule

module dff_en (input logic clk, rst_n, en, d, output logic q);
  // Synthesizes to: flop + 2:1 mux in front (mux picks d when en, else q)
  //      en
  //       |
  //  d --|1\
  //      |  |---> D  Q ---+---> q
  //  q --|0/              |
  //   ^-------------------+
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)  q <= 1'b0;
    else if (en) q <= d;
    // no else → q keeps its value (this is a FLOP, so no latch problem)
endmodule

// ------------------------------ TESTBENCH ----------------------------
module tb;
  logic clk = 0, rst_n = 1, d = 0, en = 0;
  logic q_nr, q_sr, q_ar, q_en;
  int errors = 0;

  always #5 clk = ~clk;   // period 10: rising edges at 5, 15, 25, ...

  dff_noreset   u0 (.clk, .d, .q(q_nr));
  dff_sync_rst  u1 (.clk, .rst_n, .d, .q(q_sr));
  dff_async_rst u2 (.clk, .rst_n, .d, .q(q_ar));
  dff_en        u3 (.clk, .rst_n, .en, .d, .q(q_en));

  task automatic check(input logic got, exp, input string msg);
    if (got !== exp) begin
      $display("FAIL @%0t: %s got=%b exp=%b", $time, msg, got, exp);
      errors++;
    end
  endtask

  initial begin
    // ---- load 1 into everything ----
    d = 1; en = 1;
    @(posedge clk); #1;                     // t=6
    check(q_nr, 1, "noreset loads d");
    check(q_sr, 1, "sync loads d");
    check(q_ar, 1, "async loads d");
    check(q_en, 1, "en loads d");

    // ---- assert reset in the MIDDLE of a cycle (t=8, no clock edge) ----
    #2 rst_n = 0; #1;                       // t=9
    check(q_ar, 0, "async reset acts at once");
    check(q_sr, 1, "sync reset waits for clock edge");
    check(q_en, 0, "dff_en has async reset");

    @(posedge clk); #1;                     // t=16
    check(q_sr, 0, "sync reset acted at the edge");
    check(q_nr, 1, "noreset flop ignores reset");

    // ---- release reset, test enable ----
    rst_n = 1; d = 1; en = 0;
    @(posedge clk); #1;
    check(q_en, 0, "en=0 holds old value (0)");
    check(q_ar, 1, "async flop loads after reset released");
    en = 1;
    @(posedge clk); #1;
    check(q_en, 1, "en=1 loads d");
    d = 0; en = 0;
    repeat (3) @(posedge clk); #1;
    check(q_en, 1, "en=0 holds 1 for many cycles");
    check(q_nr, 0, "noreset follows d");

    if (errors == 0) $display("All tests passed");
    else             $display("FAILED: %0d errors", errors);
    $finish;
  end
endmodule
