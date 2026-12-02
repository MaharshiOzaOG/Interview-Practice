// =====================================================================
// B03 · Data gating in a pipeline: load registers only when valid
// Notes: ../05_Power_Aware_RTL_Coding.md (sections 2 and 3)
// =====================================================================
// QUESTION
//   A 3-stage, 32-bit pipeline carries (valid, data). Each stage adds a
//   constant (stage 1: +1, stage 2: +2, stage 3: +3).
//   Input valid is 1 only ~25% of the time; when valid = 0 the input data
//   bus still carries random garbage.
//
//   pipe_free  : data registers load EVERY cycle (garbage flows through)
//   pipe_gated : data registers load ONLY when the valid for that stage = 1
//                (written as `if (v) d <= ...` → synthesis can turn that
//                 enable into a clock gate (ICG) for the 32 flops)
//
//   Both must produce identical outputs whenever valid_out = 1.
//   The TB measures:
//     - data-flop TOGGLES (switching power in the flops + next logic)
//     - "clocked flop-cycles": how many flop clock pins would see a clock
//       edge, assuming the tool clock-gates each stage on its enable.
//       Free: 96 every cycle. Gated: 32 per stage only when that stage loads.
//
// VARIATIONS
//   V1. Add a `stall` input that freezes all stages. Where does the
//       enable go now? (en = v & ~stall)
//   V2. Only the valid bits have reset: why don't the data flops need it?
//   V3. What if valid is 1 in 95% of cycles? Is gating still worth the
//       ICG cells? (no: savings are small, ICG has its own power/area)
//
// RUN
//   iverilog -g2012 -o sim B03_data_gating_pipeline.sv && vvp sim
// =====================================================================

// ------------------------------ SOLUTION -----------------------------
module pipe_free (input  logic clk, rst_n, vin,
                  input  logic [31:0] din,
                  output logic vout,
                  output logic [31:0] dout,
                  output logic [31:0] d1, d2);       // exposed for the TB
  logic v1, v2;
  always_ff @(posedge clk) begin                     // no enable: loads always
    d1   <= din + 32'd1;
    d2   <= d1  + 32'd2;
    dout <= d2  + 32'd3;
  end
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) {v1, v2, vout} <= '0;
    else        {v1, v2, vout} <= {vin, v1, v2};
endmodule

module pipe_gated (input  logic clk, rst_n, vin,
                   input  logic [31:0] din,
                   output logic vout,
                   output logic [31:0] dout,
                   output logic [31:0] d1, d2);
  logic v1, v2;
  // Each stage loads only when the data ENTERING it is valid.
  always_ff @(posedge clk) if (vin) d1   <= din + 32'd1;
  always_ff @(posedge clk) if (v1)  d2   <= d1  + 32'd2;
  always_ff @(posedge clk) if (v2)  dout <= d2  + 32'd3;

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) {v1, v2, vout} <= '0;
    else        {v1, v2, vout} <= {vin, v1, v2};
endmodule

// ------------------------------ TESTBENCH ----------------------------
module tb;
  localparam int CYC = 2000;
  logic clk = 0, rst_n = 0, vin = 0;
  logic [31:0] din = 0;
  logic vf, vg;
  logic [31:0] of, og, f1, f2, g1, g2;
  logic [95:0] fall, gall, fall_p, gall_p;
  int tog_f = 0, tog_g = 0, clk_f = 0, clk_g = 0, errors = 0, outs = 0;

  always #5 clk = ~clk;

  // number of bits that differ between two values (= toggles)
  function automatic int ntog(input logic [127:0] cur, prev);
    logic [127:0] x;
    x = cur ^ prev;
    ntog = 0;
    for (int k = 0; k < 128; k++) ntog += (x[k] === 1'b1);
  endfunction

  pipe_free  F (.clk, .rst_n, .vin, .din, .vout(vf), .dout(of), .d1(f1), .d2(f2));
  pipe_gated G (.clk, .rst_n, .vin, .din, .vout(vg), .dout(og), .d1(g1), .d2(g2));

  assign fall = {f1, f2, of};
  assign gall = {g1, g2, og};

  initial begin
    repeat (2) @(negedge clk);
    rst_n = 1;
    fall_p = fall; gall_p = gall;
    for (int i = 0; i < CYC; i++) begin
      @(negedge clk);
      tog_f += ntog(fall, fall_p);
      tog_g += ntog(gall, gall_p);
      fall_p = fall; gall_p = gall;
      // functional compare
      if (vf !== vg) begin $display("FAIL valid mismatch"); errors++; end
      if (vf) begin
        outs++;
        if (of !== og) begin $display("FAIL data %h vs %h", of, og); errors++; end
      end
      // stimulus (garbage data every cycle, valid 25%)
      din = $urandom;
      vin = ($urandom % 4 == 0);
    end
    $display("  %0d cycles, %0d valid outputs compared", CYC, outs);
    $display("  data-flop toggles : free %6d   gated %6d  (%0d%%)", tog_f, tog_g, 100*tog_g/tog_f);
    $display("  clocked flop-edges: free %6d   gated %6d  (%0d%%)", clk_f, clk_g, 100*clk_g/clk_f);
    if (tog_g * 2 > tog_f) begin $display("FAIL: gating saved too little"); errors++; end
    if (errors == 0) $display("All tests passed");
    else             $display("FAILED: %0d errors", errors);
    $finish;
  end

  // At each rising edge: which stages load? (read before the flops update)
  //   free : all 3 stages x 32 flops, every edge
  //   gated: 32 flops per stage whose enable (vin, v1, v2) is 1
  always @(posedge clk) if (rst_n) begin
    clk_f += 96;
    clk_g += 32 * (vin + G.v1 + G.v2);
  end
endmodule
