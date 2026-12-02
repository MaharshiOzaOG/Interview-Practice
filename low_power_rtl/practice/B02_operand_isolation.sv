// =====================================================================
// B02 · Operand isolation: stop a big multiplier from toggling for nothing
// Notes: ../05_Power_Aware_RTL_Coding.md (section 4)
// =====================================================================
// QUESTION
//   Buses a and b (16 bits) change EVERY cycle because other blocks use
//   them. Our multiplier result is needed only when mul_en = 1 (about
//   10% of cycles). The result is captured in a register only then.
//
//   mul_plain : multiplier inputs wired straight to a, b.
//               → the multiplier's ~hundreds of gates toggle every cycle,
//                 and 90% of that work is thrown away.
//
//   mul_iso   : add operand isolation. Hold the multiplier inputs in
//               small enable registers that load only when mul_en = 1.
//               When mul_en = 0 the inputs don't move → the multiplier
//               logic doesn't toggle.
//
//   Both must give the same result. The TB counts toggles on the
//   multiplier INPUT and OUTPUT nets (a stand-in for the switching
//   inside the multiplier).
//
// TRADE-OFF (say this in an interview)
//   Isolation adds gates/flops and may add a cycle or delay. It's worth it
//   only for BIG logic (multipliers, dividers, FP units) that sits idle
//   most of the time, not for a small adder.
//
// VARIATIONS
//   V1. AND-gate style isolation: a_iso = a & {16{mul_en}}. Keep the
//       1-cycle-same-cycle timing (no extra register). Compare toggles:
//       why does AND-to-zero toggle MORE than hold-last-value when
//       mul_en goes 1→0→1? (each switch to 0 and back flips many bits)
//   V2. Latch-based isolation (transparent latch enabled by mul_en).
//       Same toggles as hold, no extra cycle, but now you have latches.
//
// RUN
//   iverilog -g2012 -o sim B02_operand_isolation.sv && vvp sim
// =====================================================================

// ------------------------------ SOLUTION -----------------------------
// Plain: result available 1 cycle after mul_en (registered)
module mul_plain (input  logic        clk, mul_en,
                  input  logic [15:0] a, b,
                  output logic [31:0] p,
                  output logic [15:0] mi_a, mi_b,     // exposed only for TB measuring
                  output logic [31:0] mo);
  assign mi_a = a;
  assign mi_b = b;
  assign mo   = mi_a * mi_b;                      // toggles every cycle
  always_ff @(posedge clk) if (mul_en) p <= mo;
endmodule

// Isolated: register operands only when needed, multiply next cycle.
// Result available 2 cycles after mul_en (one extra cycle of latency).
module mul_iso (input  logic        clk, rst_n, mul_en,
                input  logic [15:0] a, b,
                output logic [31:0] p,
                output logic [15:0] mi_a, mi_b,
                output logic [31:0] mo);
  logic en_q;
  always_ff @(posedge clk) if (mul_en) begin mi_a <= a; mi_b <= b; end  // hold otherwise
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) en_q <= 1'b0; else en_q <= mul_en;
  assign mo = mi_a * mi_b;                        // inputs still → no toggling
  always_ff @(posedge clk) if (en_q) p <= mo;
endmodule

// ------------------------------ TESTBENCH ----------------------------
module tb;
  localparam int CYC = 2000;
  logic clk = 0, rst_n = 0, mul_en = 0;
  logic [15:0] a = 0, b = 0;
  logic [31:0] p1, p2, mo1, mo2, mo1_p, mo2_p;
  logic [15:0] ia1, ib1, ia2, ib2, ia1_p, ib1_p, ia2_p, ib2_p;
  int t_plain = 0, t_iso = 0, errors = 0, ops = 0;
  logic [31:0] expq [$];

  always #5 clk = ~clk;

  // number of bits that differ between two values (= toggles)
  function automatic int ntog(input logic [127:0] cur, prev);
    logic [127:0] x;
    x = cur ^ prev;
    ntog = 0;
    for (int k = 0; k < 128; k++) ntog += (x[k] === 1'b1);
  endfunction

  mul_plain P (.clk, .mul_en, .a, .b, .p(p1), .mi_a(ia1), .mi_b(ib1), .mo(mo1));
  mul_iso   I (.clk, .rst_n, .mul_en, .a, .b, .p(p2), .mi_a(ia2), .mi_b(ib2), .mo(mo2));

  initial begin
    repeat (2) @(negedge clk);
    rst_n = 1;
    ia1_p = ia1; ib1_p = ib1; mo1_p = mo1; ia2_p = ia2; ib2_p = ib2; mo2_p = mo2;
    for (int i = 0; i < CYC; i++) begin
      @(negedge clk);
      // count net toggles since last cycle
      t_plain += ntog(ia1, ia1_p) + ntog(ib1, ib1_p) + ntog(mo1, mo1_p);
      t_iso   += ntog(ia2, ia2_p) + ntog(ib2, ib2_p) + ntog(mo2, mo2_p);
      ia1_p = ia1; ib1_p = ib1; mo1_p = mo1; ia2_p = ia2; ib2_p = ib2; mo2_p = mo2;
      // new stimulus
      a = $urandom; b = $urandom;
      mul_en = ($urandom % 10 == 0);
      if (mul_en) begin expq.push_back(a * b); ops++; end
    end
    @(negedge clk); mul_en = 0;
    repeat (3) @(negedge clk);
    // functional check: both hold the LAST product
    if (p1 !== expq[$] || p2 !== expq[$]) begin
      $display("FAIL: p1=%h p2=%h exp=%h", p1, p2, expq[$]); errors++;
    end
    $display("  %0d cycles, multiplier really used %0d times", CYC, ops);
    $display("  plain   : %6d toggles on multiplier in/out nets", t_plain);
    $display("  isolated: %6d toggles  (%0d%% of plain)", t_iso, 100*t_iso/t_plain);
    if (t_iso * 3 > t_plain) begin $display("FAIL: isolation saved too little"); errors++; end
    if (errors == 0) $display("All tests passed");
    else             $display("FAILED: %0d errors", errors);
    $finish;
  end

  // every product must match, in order (plain: 1 cycle, iso: 2 cycles)
  int k1 = 0, k2 = 0;
  logic en_d1 = 0, en_d2 = 0;
  always @(posedge clk) begin
    #1;
    if (en_d1) begin
      if (p1 !== expq[k1]) begin $display("FAIL plain op %0d", k1); errors++; end
      k1++;
    end
    if (en_d2) begin
      if (p2 !== expq[k2]) begin $display("FAIL iso op %0d", k2); errors++; end
      k2++;
    end
  end
  always @(posedge clk) begin en_d2 <= en_d1; en_d1 <= mul_en; end
endmodule
