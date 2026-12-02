// =====================================================================
// B01 · Same job, different toggles: binary vs Gray vs one-hot counters
// Notes: ../04_Power_Basics_Dynamic_Leakage.md (activity factor α)
//        ../05_Power_Aware_RTL_Coding.md (section 6, encoding)
// =====================================================================
// QUESTION
//   Build three free-running counters that step through the same number
//   of states, then let the testbench COUNT how many flop bits toggle.
//   Fewer toggles = lower α = lower dynamic power in the counter flops.
//
//     1. bin_cnt   : 3-bit binary   000,001,010,011,100,...
//     2. gray_cnt  : 3-bit Gray     000,001,011,010,110,111,101,100,...
//     3. onehot_cnt: 8-bit one-hot  00000001,00000010,... (a ring)
//
//   Expected per step:  binary ≈ 2 bits (average 2 - 2/2^N),  Gray = 1 bit,
//                       one-hot = 2 bits (one bit turns off, the next turns on)
//
// THINK
//   - One-hot toggles 2 bits/step but has 8 flops instead of 3
//     (more area, more clock load, more leakage). Its benefit is that
//     decoding the state is a single wire (less logic toggling).
//   - So "fewest toggles" isn't the whole answer: count flops AND logic too.
//
// VARIATIONS
//   V1. Make N a parameter and print toggles/step for N = 4, 8.
//   V2. Add a Johnson counter (twisted ring, 2N states with N flops,
//       1 toggle per step). Compare with Gray.
//   V3. Add an `en` input; the counter only steps when en = 1. How does
//       toggle count change if en is 1 only 10% of the time?
//
// RUN
//   iverilog -g2012 -o sim B01_counter_encoding_toggles.sv && vvp sim
// =====================================================================

// ------------------------------ SOLUTION -----------------------------
module bin_cnt (input logic clk, rst_n, output logic [2:0] q);
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) q <= '0;
    else        q <= q + 1'b1;
endmodule

module gray_cnt (input logic clk, rst_n, output logic [2:0] g);
  // Keep the state IN Gray code. next = gray( binary(g) + 1 )
  logic [2:0] b, b_next;
  // Gray → binary: each binary bit = XOR of that Gray bit and all higher ones
  assign b[2]   = g[2];
  assign b[1]   = g[2] ^ g[1];
  assign b[0]   = g[2] ^ g[1] ^ g[0];
  assign b_next = b + 1'b1;
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) g <= '0;
    else        g <= b_next ^ (b_next >> 1);   // binary → Gray
endmodule

module onehot_cnt (input logic clk, rst_n, output logic [7:0] oh);
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) oh <= 8'b0000_0001;
    else        oh <= {oh[6:0], oh[7]};        // rotate left
endmodule

// ------------------------------ TESTBENCH ----------------------------
module tb;
  localparam int STEPS = 800;     // 100 full laps of 8 states
  logic clk = 0, rst_n = 0;
  logic [2:0] qb, qg, qb_p, qg_p;
  logic [7:0] qo, qo_p;
  int tb_b = 0, tb_g = 0, tb_o = 0, errors = 0;

  always #5 clk = ~clk;

  // number of bits that differ between two values (= toggles)
  function automatic int ntog(input logic [127:0] cur, prev);
    logic [127:0] x;
    x = cur ^ prev;
    ntog = 0;
    for (int k = 0; k < 128; k++) ntog += (x[k] === 1'b1);
  endfunction

  bin_cnt    U1 (.clk, .rst_n, .q(qb));
  gray_cnt   U2 (.clk, .rst_n, .g(qg));
  onehot_cnt U3 (.clk, .rst_n, .oh(qo));

  initial begin
    repeat (2) @(negedge clk);
    rst_n = 1;
    qb_p = qb; qg_p = qg; qo_p = qo;
    for (int i = 0; i < STEPS; i++) begin
      @(negedge clk);
      tb_b += ntog(qb, qb_p);
      tb_g += ntog(qg, qg_p);
      tb_o += ntog(qo, qo_p);
      if (ntog(qg, qg_p) != 1) begin
        $display("FAIL: Gray counter changed %0d bits", ntog(qg, qg_p)); errors++;
      end
      if ($countones(qo) != 1) begin $display("FAIL: one-hot broken"); errors++; end
      qb_p = qb; qg_p = qg; qo_p = qo;
    end
    $display("  %0d steps   (toggles = flop bits that changed)", STEPS);
    $display("  binary  (3 flops): %4d toggles = %0.2f per step", tb_b, real'(tb_b)/STEPS);
    $display("  Gray    (3 flops): %4d toggles = %0.2f per step", tb_g, real'(tb_g)/STEPS);
    $display("  one-hot (8 flops): %4d toggles = %0.2f per step", tb_o, real'(tb_o)/STEPS);
    if (!(tb_g < tb_b)) begin $display("FAIL: Gray should toggle less"); errors++; end
    if (errors == 0) $display("All tests passed");
    else             $display("FAILED: %0d errors", errors);
    $finish;
  end
endmodule
