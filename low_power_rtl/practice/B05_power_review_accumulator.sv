// =====================================================================
// B05 · Power code review: find and fix 5 power problems
// Notes: ../05_Power_Aware_RTL_Coding.md (checklist at the end)
// =====================================================================
// QUESTION (interview style: "review this RTL for power")
//   acc_bad adds up every group of 4 VALID input samples and outputs the
//   sum. It works, but it wastes power. Find the problems, then write
//   acc_good with the SAME behaviour (same out_valid, same out when
//   out_valid = 1).
//
//   module acc_bad: see below. Read it and list the problems BEFORE
//   looking at the answer in acc_good's comment.
//
//   Valid input arrives only ~20% of the time; din carries random
//   garbage when valid = 0.
//
// VARIATIONS
//   V1. Make the group size a parameter (N samples, N a power of 2).
//   V2. Output the AVERAGE instead (sum >> 2): any power cost? (no, a
//       shift is just wiring)
//   V3. The block is idle for 1000s of cycles between bursts. What would
//       you do at the system level? (clock-gate the whole block, or
//       power-gate it: Part C)
//
// RUN
//   iverilog -g2012 -o sim B05_power_review_accumulator.sv && vvp sim
// =====================================================================

// ------------------------- THE CODE TO REVIEW ------------------------
module acc_bad (input  logic        clk, rst_n, valid,
                input  logic [15:0] din,
                output logic        out_valid,
                output logic [17:0] out);
  logic [15:0] d_q;
  logic        v_q;
  logic [1:0]  cnt;
  logic [17:0] sum;
  logic [31:0] dbg_cycles;

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) d_q <= '0;
    else        d_q <= din;

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) v_q <= 1'b0;
    else        v_q <= valid;

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) begin cnt <= '0; sum <= '0; end
    else if (v_q) begin
      cnt <= cnt + 1'b1;
      sum <= (cnt == 2'd0) ? {2'b0, d_q} : sum + d_q;
    end

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) begin out_valid <= 1'b0; out <= '0; end
    else begin
      out_valid <= v_q && (cnt == 2'd3);
      out       <= (v_q && cnt == 2'd3) ? sum + d_q : '0;
    end

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) dbg_cycles <= '0;
    else        dbg_cycles <= dbg_cycles + 1'b1;
endmodule

// ------------------------------ SOLUTION -----------------------------
// Problems found in acc_bad:
//   P1. d_q loads garbage EVERY cycle   → load only when valid (data gating;
//       synthesis can also clock-gate these 16 flops).
//   P2. d_q has a reset it doesn't need  → datapath flop, v_q tells if it is
//       meaningful. Removing reset = smaller flops + less reset routing.
//   P3. out is forced to 0 when not valid → 0 → value → 0 flips many bits
//       twice per result. HOLD the last value instead (load only when valid).
//   P4. dbg_cycles: a 32-bit counter that toggles every cycle and is never
//       used by anything → delete it (or put it behind a debug enable).
//       Its bit 0 toggles EVERY cycle, bit 1 every 2 cycles, ... ≈ 2 toggles/cycle
//       plus 32 flops of clock load forever.
//   P5. out/sum: only update when needed. out has an enable now (P3); sum
//       already has one (v_q). Both can become clock-gated banks.
module acc_good (input  logic        clk, rst_n, valid,
                 input  logic [15:0] din,
                 output logic        out_valid,
                 output logic [17:0] out);
  logic [15:0] d_q;
  logic        v_q;
  logic [1:0]  cnt;
  logic [17:0] sum;
  logic        last;      // this sample completes a group of 4

  // P1 + P2: datapath flop, loads only on valid, no reset
  always_ff @(posedge clk)
    if (valid) d_q <= din;

  // control flops keep their reset
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) v_q <= 1'b0;
    else        v_q <= valid;

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)   cnt <= '0;
    else if (v_q) cnt <= cnt + 1'b1;

  always_ff @(posedge clk)
    if (v_q) sum <= (cnt == 2'd0) ? {2'b0, d_q} : sum + d_q;

  assign last = v_q && (cnt == 2'd3);

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) out_valid <= 1'b0;
    else        out_valid <= last;

  // P3: hold the value between results (no forced zero)
  always_ff @(posedge clk)
    if (last) out <= sum + d_q;

  // P4: debug counter removed
endmodule

// ------------------------------ TESTBENCH ----------------------------
module tb;
  localparam int CYC = 3000;
  logic clk = 0, rst_n = 0, valid = 0;
  logic [15:0] din = 0;
  logic ov_b, ov_g;
  logic [17:0] o_b, o_g;
  int tog_b = 0, tog_g = 0, results = 0, errors = 0;

  always #5 clk = ~clk;

  // number of bits that differ between two values (= toggles)
  function automatic int ntog(input logic [127:0] cur, prev);
    logic [127:0] x;
    x = cur ^ prev;
    ntog = 0;
    for (int k = 0; k < 128; k++) ntog += (x[k] === 1'b1);
  endfunction

  acc_bad  B (.clk, .rst_n, .valid, .din, .out_valid(ov_b), .out(o_b));
  acc_good G (.clk, .rst_n, .valid, .din, .out_valid(ov_g), .out(o_g));

  // every register bit in each design, concatenated
  logic [127:0] rb, rg, rb_p, rg_p;
  assign rb = {B.d_q, B.v_q, B.cnt, B.sum, B.out_valid, B.out, B.dbg_cycles};
  assign rg = {G.d_q, G.v_q, G.cnt, G.sum, G.out_valid, G.out};

  initial begin
    repeat (2) @(negedge clk);
    rst_n = 1;
    @(negedge clk);
    rb_p = rb; rg_p = rg;
    for (int i = 0; i < CYC; i++) begin
      @(negedge clk);
      tog_b += ntog(rb, rb_p);
      tog_g += ntog(rg, rg_p);
      rb_p = rb; rg_p = rg;
      if (ov_b !== ov_g) begin $display("FAIL out_valid mismatch"); errors++; end
      if (ov_b) begin
        results++;
        if (o_b !== o_g) begin $display("FAIL out %0d vs %0d", o_b, o_g); errors++; end
      end
      din   = $urandom;                 // garbage when not valid
      valid = ($urandom % 5 == 0);      // 20% valid
    end
    $display("  %0d cycles, %0d results compared", CYC, results);
    $display("  register-bit toggles: bad %6d   good %6d  (%0d%%)", tog_b, tog_g, 100*tog_g/tog_b);
    if (tog_g * 2 > tog_b) begin $display("FAIL: expected a bigger saving"); errors++; end
    if (errors == 0) $display("All tests passed");
    else             $display("FAILED: %0d errors", errors);
    $finish;
  end
endmodule
