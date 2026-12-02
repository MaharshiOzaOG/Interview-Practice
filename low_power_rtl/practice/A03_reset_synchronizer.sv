// =====================================================================
// A03 · Reset synchronizer: "asynchronous assert, synchronous de-assert"
// Notes: ../01_Logic_Basics_FF_Latch_Reset.md (section 5) and ../03_CDC_Basics.md
// =====================================================================
// QUESTION
//   An external reset arst_n can go low or high at ANY time.
//   Build a block that outputs rst_n_sync such that:
//     - when arst_n goes LOW, rst_n_sync goes LOW at once (no clock needed:
//       the clock may be stopped or not running yet during reset)
//     - when arst_n goes HIGH, rst_n_sync goes HIGH only on a clock edge,
//       2 clocks later (so every flop leaves reset in the same cycle)
//
// HINT
//   Two flops in series, both with async reset. Feed a constant 1 into
//   the first one.
//
// VARIATIONS
//   V1. Make the number of stages a parameter (2 or 3).
//   V2. Active-high version (arst → rst_sync).
//   V3. Why is the D input of the first flop tied to 1 and not to arst_n?
//
// RUN
//   iverilog -g2012 -o sim A03_reset_synchronizer.sv && vvp sim
// =====================================================================

// ------------------------------ SOLUTION -----------------------------
module reset_sync (input  logic clk, arst_n,
                   output logic rst_n_sync);
  logic ff1, ff2;
  //        1 ──► [ff1] ──► [ff2] ──► rst_n_sync
  //                ▲         ▲
  //   arst_n ──────┴─────────┘  (async clear on both)
  always_ff @(posedge clk or negedge arst_n)
    if (!arst_n) begin ff1 <= 1'b0; ff2 <= 1'b0; end
    else         begin ff1 <= 1'b1; ff2 <= ff1;  end
  assign rst_n_sync = ff2;
endmodule

// ------------------------------ TESTBENCH ----------------------------
module tb;
  logic clk = 0, arst_n = 0, rst_n_sync;
  int errors = 0;
  always #5 clk = ~clk;          // rising edges at 5, 15, 25, ...

  reset_sync dut (.clk, .arst_n, .rst_n_sync);

  task automatic check(input logic got, exp, input string msg);
    if (got !== exp) begin
      $display("FAIL @%0t: %s got=%b exp=%b", $time, msg, got, exp);
      errors++;
    end
  endtask

  initial begin
    #12;                         // in reset for a while
    check(rst_n_sync, 0, "in reset");

    // De-assert in the middle of a cycle (t=12)
    arst_n = 1;
    #1  check(rst_n_sync, 0, "not released immediately");
    @(posedge clk); #1;          // 1st edge (t=15): ff1=1, ff2=0
    check(rst_n_sync, 0, "still 0 after 1 edge");
    @(posedge clk); #1;          // 2nd edge (t=25): ff2=1
    check(rst_n_sync, 1, "released after 2 edges, aligned to clk");

    // Assert in the middle of a cycle: must act immediately
    #2 arst_n = 0; #1;
    check(rst_n_sync, 0, "assert is immediate (async)");

    if (errors == 0) $display("All tests passed");
    else             $display("FAILED: %0d errors", errors);
    $finish;
  end
endmodule
