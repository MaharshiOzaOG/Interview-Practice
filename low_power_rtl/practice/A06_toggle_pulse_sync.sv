// =====================================================================
// A06 · Pulse synchronizer (toggle method): fast domain → slow domain
// Notes: ../03_CDC_Basics.md
// =====================================================================
// QUESTION
//   Domain A (fast, 4 ns period) makes 1-cycle pulses `pulse_a`.
//   Domain B (slow, 10 ns period) must see exactly ONE 1-cycle pulse
//   `pulse_b` for every pulse_a.
//
//   A plain 2-flop synchronizer on pulse_a does NOT work: the pulse is
//   only 4 ns wide, so the slow clock can miss it completely.
//   The testbench also runs that naive version so you can see it miss.
//
// IDEA
//   Turn the pulse into a LEVEL change (a toggle), which stays put
//   until the next pulse. Sync the level. Turn it back into a pulse
//   with XOR (any edge → one pulse).
//
//     pulse_a ─► [toggle flop] ─► 2-FF sync (clk_b) ─► XOR edge detect ─► pulse_b
//
// LIMIT
//   Pulses must be spaced far enough apart (~3 B-clock cycles) or two
//   toggles can cancel. If they can come back-to-back, use a handshake
//   (A07) or an async FIFO (A08).
//
// VARIATIONS
//   V1. Add a `busy_a` output that tells domain A not to send yet
//       (needs feedback from B → this becomes a handshake, see A07).
//   V2. Slow → fast direction: does a plain 2-FF + edge detect work?
//       (yes, if the pulse is stretched to ≥ 1 B cycle... think why)
//
// RUN
//   iverilog -g2012 -o sim A06_toggle_pulse_sync.sv && vvp sim
// =====================================================================

// ------------------------------ SOLUTION -----------------------------
module pulse_sync (input  logic clk_a, rst_a_n, pulse_a,
                   input  logic clk_b, rst_b_n,
                   output logic pulse_b);
  logic tog_a;                 // flips on every pulse_a
  logic s1, s2, s3;            // s1,s2 = 2-FF sync ; s3 = delayed copy

  always_ff @(posedge clk_a or negedge rst_a_n)
    if (!rst_a_n)     tog_a <= 1'b0;
    else if (pulse_a) tog_a <= ~tog_a;

  always_ff @(posedge clk_b or negedge rst_b_n)
    if (!rst_b_n) {s3, s2, s1} <= 3'b000;
    else          {s3, s2, s1} <= {s2, s1, tog_a};

  assign pulse_b = s2 ^ s3;    // level changed → one pulse
endmodule

// Naive version (WRONG): just 2-FF the pulse itself
module naive_pulse_sync (input logic clk_b, rst_b_n, pulse_a,
                         output logic pulse_b);
  logic s1, s2, s3;
  always_ff @(posedge clk_b or negedge rst_b_n)
    if (!rst_b_n) {s3, s2, s1} <= 3'b000;
    else          {s3, s2, s1} <= {s2, s1, pulse_a};
  assign pulse_b = s2 & ~s3;
endmodule

// ------------------------------ TESTBENCH ----------------------------
module tb;
  logic clk_a = 0, clk_b = 0, rst_n = 0, pulse_a = 0;
  logic pulse_b, naive_b;
  int sent = 0, seen = 0, seen_naive = 0, errors = 0;

  always #2 clk_a = ~clk_a;    // 4 ns  (fast)
  always #5 clk_b = ~clk_b;    // 10 ns (slow)

  pulse_sync       dut (.clk_a, .rst_a_n(rst_n), .pulse_a,
                        .clk_b, .rst_b_n(rst_n), .pulse_b);
  naive_pulse_sync bad (.clk_b, .rst_b_n(rst_n), .pulse_a, .pulse_b(naive_b));

  always @(posedge clk_b) begin
    if (pulse_b) seen++;
    if (naive_b) seen_naive++;
  end

  initial begin
    repeat (3) @(posedge clk_b);
    rst_n = 1;
    for (int i = 0; i < 30; i++) begin
      @(posedge clk_a) pulse_a <= 1; sent++;
      @(posedge clk_a) pulse_a <= 0;
      repeat (8 + $urandom % 6) @(posedge clk_a);   // ≥ 3 B cycles apart
    end
    repeat (6) @(posedge clk_b);
    $display("  pulses sent = %0d", sent);
    $display("  toggle sync saw = %0d   (must be equal)", seen);
    $display("  naive 2-FF saw  = %0d   (misses some: that's the bug)", seen_naive);
    if (seen != sent) errors++;
    if (errors == 0) $display("All tests passed");
    else             $display("FAILED: %0d errors", errors);
    $finish;
  end
endmodule
