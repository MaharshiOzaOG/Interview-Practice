// =====================================================================
// A05 · 2-flop synchronizer + edge detector (single-bit LEVEL crossing)
// Notes: ../03_CDC_Basics.md
// =====================================================================
// QUESTION
//   A 1-bit LEVEL signal `lvl_a` comes from clock domain A.
//   Domain B (a different, unrelated clock) needs:
//     - lvl_b   : a safe copy of the level in domain B
//     - rise_b  : a ONE-cycle pulse in domain B each time the level rises
//
//   Rules:
//     - the source signal must come straight from a flop in domain A
//       (no logic between that flop and the synchronizer)
//     - nothing in domain B may use the output of the FIRST sync flop
//
// VARIATIONS
//   V1. Also make fall_b (pulse on falling edge) and any_edge_b.
//   V2. Parameter STAGES = 2 or 3. When would you use 3? (very fast clocks,
//       high MTBF target)
//   V3. What breaks if lvl_a stays high for less than 1 domain-B cycle?
//       (it can be missed completely: see A06 for the fix)
//
// RUN
//   iverilog -g2012 -o sim A05_sync_2ff_edge_detect.sv && vvp sim
// =====================================================================

// ------------------------------ SOLUTION -----------------------------
module sync_2ff (input logic clk, rst_n, d_async, output logic q_sync);
  logic meta;    // may go metastable: NEVER use this signal anywhere else
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) begin meta <= 1'b0; q_sync <= 1'b0; end
    else        begin meta <= d_async; q_sync <= meta; end
endmodule

module level_cross (input  logic clk_b, rst_b_n,
                    input  logic lvl_a,          // from a domain-A flop
                    output logic lvl_b, rise_b);
  logic lvl_b_q;    // lvl_b delayed by one B clock
  sync_2ff s (.clk(clk_b), .rst_n(rst_b_n), .d_async(lvl_a), .q_sync(lvl_b));

  always_ff @(posedge clk_b or negedge rst_b_n)
    if (!rst_b_n) lvl_b_q <= 1'b0;
    else          lvl_b_q <= lvl_b;

  //  lvl_b    : 0 0 1 1 1 0
  //  lvl_b_q  : 0 0 0 1 1 1
  //  rise_b   : 0 0 1 0 0 0   = lvl_b & ~lvl_b_q
  assign rise_b = lvl_b & ~lvl_b_q;
endmodule

// ------------------------------ TESTBENCH ----------------------------
module tb;
  logic clk_a = 0, clk_b = 0, rst_n = 0;
  logic lvl_a = 0, lvl_b, rise_b;
  int rises_sent = 0, rises_seen = 0, errors = 0;

  always #5   clk_a = ~clk_a;    // 100 MHz
  always #3.5 clk_b = ~clk_b;    // ~143 MHz, unrelated

  level_cross dut (.clk_b, .rst_b_n(rst_n), .lvl_a, .lvl_b, .rise_b);

  // count pulses in domain B and check each is exactly 1 cycle wide
  logic rise_b_q = 0;
  always @(posedge clk_b) begin
    if (rise_b) rises_seen++;
    if (rise_b && rise_b_q) begin
      $display("FAIL: pulse longer than 1 cycle"); errors++;
    end
    rise_b_q <= rise_b;
  end

  initial begin
    repeat (3) @(posedge clk_a);
    rst_n = 1;
    for (int i = 0; i < 20; i++) begin
      // lvl_a is driven from domain A, held for several A cycles
      @(posedge clk_a); lvl_a <= 1; rises_sent++;
      repeat (2 + $urandom % 4) @(posedge clk_a);
      lvl_a <= 0;
      repeat (2 + $urandom % 4) @(posedge clk_a);
    end
    repeat (10) @(posedge clk_b);
    $display("  rises sent = %0d, pulses seen in B = %0d", rises_sent, rises_seen);
    if (rises_seen != rises_sent) errors++;
    if (errors == 0) $display("All tests passed");
    else             $display("FAILED: %0d errors", errors);
    $finish;
  end
endmodule
