// =====================================================================
// B04 · Glitch power: XOR chain vs XOR tree (with real gate delays)
// Notes: ../04_Power_Basics_Dynamic_Leakage.md (section 4, glitches)
//        ../05_Power_Aware_RTL_Coding.md (section 7)
// =====================================================================
// QUESTION
//   Compute 8-bit parity two ways, each XOR gate having 1 ns delay:
//
//   CHAIN (depth 7)                        TREE (depth 3)
//   i0─┐                                   i0,i1─(^)─┐
//   i1─(^)─┐                                         (^)─┐
//   i2─────(^)─┐                           i2,i3─(^)─┘   │
//   i3─────────(^)─ ... ─(^)─► p           i4,i5─(^)─┐   (^)─► p
//                                                    (^)─┘
//                                          i6,i7─(^)─┘
//
//   All 8 inputs change at the SAME time (they come from one register).
//   In the chain, signals reach each gate at different times, so the
//   output can flip several times before settling. Each extra flip is
//   a GLITCH: real switching power that does no useful work.
//
//   The TB counts every transition on the output and on all internal
//   nets, for both versions, and checks that the final value is right.
//
// WHY THE SPECIAL GATE MODEL?
//   `always @(a or b) y <= #1 a ^ b;` is a TRANSPORT delay: every input
//   change produces an output event, so glitches are visible like in
//   real silicon. (A plain `assign #1` uses INERTIAL delay and swallows
//   short pulses, which hides what we want to see.)
//
// VARIATIONS
//   V1. 16-bit parity: how much worse does the chain get?
//   V2. Put a flop after p. How many times can the FLOP output toggle per
//       cycle? (at most once: glitches stop at a flop, but the logic
//       before it has already burned the power)
//   V3. An adder is a "chain" too (ripple carry). Why do glitches make
//       a ripple-carry adder + multiplier especially power hungry?
//
// RUN
//   iverilog -g2012 -o sim B04_glitch_chain_vs_tree.sv && vvp sim
// =====================================================================
`timescale 1ns/1ps

// ------------------------------ SOLUTION -----------------------------
module xor2_d (input logic a, b, output logic y);
  initial y = 0;
  always @(a or b) y <= #1 a ^ b;      // 1 ns transport delay
endmodule

module parity_chain (input logic [7:0] i, output logic p, output logic [6:0] n);
  // n[0] = i0^i1, n[1] = n[0]^i2, ..., n[6] = p
  xor2_d g0 (.a(i[0]), .b(i[1]), .y(n[0]));
  genvar k;
  for (k = 1; k < 7; k++) begin : G
    xor2_d gk (.a(n[k-1]), .b(i[k+1]), .y(n[k]));
  end
  assign p = n[6];
endmodule

module parity_tree (input logic [7:0] i, output logic p, output logic [6:0] n);
  // level 1
  xor2_d a0 (.a(i[0]), .b(i[1]), .y(n[0]));
  xor2_d a1 (.a(i[2]), .b(i[3]), .y(n[1]));
  xor2_d a2 (.a(i[4]), .b(i[5]), .y(n[2]));
  xor2_d a3 (.a(i[6]), .b(i[7]), .y(n[3]));
  // level 2
  xor2_d b0 (.a(n[0]), .b(n[1]), .y(n[4]));
  xor2_d b1 (.a(n[2]), .b(n[3]), .y(n[5]));
  // level 3
  xor2_d c0 (.a(n[4]), .b(n[5]), .y(n[6]));
  assign p = n[6];
endmodule

// ------------------------------ TESTBENCH ----------------------------
module tb;
  localparam int VEC = 500;
  logic [7:0] in = 0;
  logic pc, pt;
  logic [6:0] nc, nt;
  int out_c = 0, out_t = 0, all_c = 0, all_t = 0, useful = 0, errors = 0;

  parity_chain C (.i(in), .p(pc), .n(nc));
  parity_tree  T (.i(in), .p(pt), .n(nt));

  // count EVERY transition (including glitches)
  always @(pc) out_c++;
  always @(pt) out_t++;
  for (genvar k = 0; k < 7; k++) begin : CNT
    always @(nc[k]) all_c++;
    always @(nt[k]) all_t++;
  end

  initial begin
    #20;
    out_c = 0; out_t = 0; all_c = 0; all_t = 0;
    for (int v = 0; v < VEC; v++) begin
      logic old_p;
      old_p = ^in;
      in = $urandom;                     // all 8 bits change at the same instant
      if ((^in) != old_p) useful++;      // the ONE transition we actually need
      #20;                               // plenty of time to settle
      if (pc !== ^in || pt !== ^in) begin
        $display("FAIL: parity wrong in=%b chain=%b tree=%b", in, pc, pt); errors++;
      end
    end
    $display("  %0d input vectors; output really needed to change %0d times", VEC, useful);
    $display("  CHAIN: output transitions %5d   all-net transitions %5d", out_c, all_c);
    $display("  TREE : output transitions %5d   all-net transitions %5d", out_t, all_t);
    $display("  extra output flips (glitches): chain %0d, tree %0d", out_c - useful, out_t - useful);
    if (!(out_c > out_t)) begin $display("FAIL: chain should glitch more"); errors++; end
    if (errors == 0) $display("All tests passed");
    else             $display("FAILED: %0d errors", errors);
    $finish;
  end
endmodule
