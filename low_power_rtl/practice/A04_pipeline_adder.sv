// =====================================================================
// A04 · Pipelining: add four numbers in 1 stage vs 2 stages
// Notes: ../02_Timing_Setup_Hold_Pipelining.md
// =====================================================================
// QUESTION
//   y = a + b + c + d   (8-bit inputs, 10-bit result)
//
//   1. add4_1stage : compute everything in ONE clock cycle, register y.
//        Critical path = 2 adders (a+b, then +(c+d)).  Latency = 1.
//
//   2. add4_2stage : split it with a pipeline register:
//        stage 1: s_ab = a + b ;  s_cd = c + d      (register both)
//        stage 2: y    = s_ab + s_cd                (register y)
//        Critical path = 1 adder. Latency = 2. Throughput = still 1 per clock.
//
//      Also carry a valid bit along the pipe: valid_out must line up
//      exactly with the y it belongs to.
//
// VARIATIONS
//   V1. Add a 3rd stage. What happens to latency? To max frequency?
//   V2. Only update stage registers when valid is 1 (this is "data gating",
//       a power trick you will see again in Part B: flops whose input
//       is not needed don't toggle).
//   V3. Add a stall input: when stall = 1 every stage holds its value.
//
// RUN
//   iverilog -g2012 -o sim A04_pipeline_adder.sv && vvp sim
// =====================================================================

// ------------------------------ SOLUTION -----------------------------
module add4_1stage (input  logic clk,
                    input  logic [7:0] a, b, c, d,
                    output logic [9:0] y);
  //  a ─┐
  //     (+)─┐
  //  b ─┘   (+)──► [reg] ──► y        2 adders between flops
  //  c ─┐   │
  //     (+)─┘
  //  d ─┘
  always_ff @(posedge clk)
    y <= a + b + c + d;
endmodule

module add4_2stage (input  logic clk, rst_n,
                    input  logic valid_in,
                    input  logic [7:0] a, b, c, d,
                    output logic valid_out,
                    output logic [9:0] y);
  //  a,b ─(+)─► [s_ab] ─┐
  //                     (+)─► [y]        1 adder between flops
  //  c,d ─(+)─► [s_cd] ─┘
  //  valid_in ─► [v1] ──────► [valid_out]
  logic [8:0] s_ab, s_cd;
  logic       v1;

  // Stage 1
  always_ff @(posedge clk) begin
    s_ab <= a + b;
    s_cd <= c + d;
  end
  // Stage 2
  always_ff @(posedge clk)
    y <= s_ab + s_cd;

  // Valid pipeline needs reset (data pipeline does not: see notes 01)
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) begin v1 <= 1'b0; valid_out <= 1'b0; end
    else        begin v1 <= valid_in; valid_out <= v1; end
endmodule

// ------------------------------ TESTBENCH ----------------------------
module tb;
  logic clk = 0, rst_n = 0, valid_in = 0, valid_out;
  logic [7:0] a = 0, b = 0, c = 0, d = 0;
  logic [9:0] y1, y2;
  logic [9:0] exp_hist [0:2];    // expected sum of last 3 cycles
  logic       val_hist [0:2];
  int errors = 0, checked = 0;

  always #5 clk = ~clk;

  add4_1stage u1 (.clk, .a, .b, .c, .d, .y(y1));
  add4_2stage u2 (.clk, .rst_n, .valid_in, .a, .b, .c, .d, .valid_out, .y(y2));

  initial begin
    for (int i = 0; i < 3; i++) begin exp_hist[i] = 0; val_hist[i] = 0; end
    repeat (2) @(negedge clk);
    rst_n = 1;
    for (int cyc = 0; cyc < 40; cyc++) begin
      // drive new inputs on negedge (away from the rising edge)
      @(negedge clk);
      a = $urandom; b = $urandom; c = $urandom; d = $urandom;
      valid_in = $urandom % 2;
      // shift expected history: [0]=this cycle, [1]=1 ago, [2]=2 ago
      exp_hist[2] = exp_hist[1]; exp_hist[1] = exp_hist[0];
      exp_hist[0] = a + b + c + d;
      val_hist[2] = val_hist[1]; val_hist[1] = val_hist[0];
      val_hist[0] = valid_in;

      @(posedge clk); #1;
      // 1-stage: result of THIS cycle's inputs appears after 1 edge
      if (y1 !== exp_hist[0]) begin
        $display("FAIL 1-stage cyc %0d: got %0d exp %0d", cyc, y1, exp_hist[0]);
        errors++;
      end
      // 2-stage: result of LAST cycle's inputs appears now (latency 2)
      if (cyc >= 1) begin
        if (valid_out !== val_hist[1]) begin
          $display("FAIL valid cyc %0d", cyc); errors++;
        end
        if (valid_out && y2 !== exp_hist[1]) begin
          $display("FAIL 2-stage cyc %0d: got %0d exp %0d", cyc, y2, exp_hist[1]);
          errors++;
        end
        if (valid_out) checked++;
      end
    end
    $display("  checked %0d valid outputs from the 2-stage pipe", checked);
    if (errors == 0) $display("All tests passed");
    else             $display("FAILED: %0d errors", errors);
    $finish;
  end
endmodule
