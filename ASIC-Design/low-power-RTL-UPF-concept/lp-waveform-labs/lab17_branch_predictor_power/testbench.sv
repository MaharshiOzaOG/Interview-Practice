`timescale 1ns/1ps
// Lab 17 testbench - one program, one nap, five ways to handle the predictor.
//   MODE 0  long sleep: tables lost, swept clean on wake-up
//   MODE 1  short sleep: tables and history kept
//   MODE 2  short sleep: tables kept, history not kept
//   MODE 3  BUG: tables kept, but reset starts the sweep anyway
//   MODE 4  BUG: long sleep, and nobody sweeps
module tb;
  parameter MODE = 1;
  localparam PENALTY = 13;                    // lost cycles for each wrong guess
  reg clk = 0; always #0.5 clk = ~clk;        // 1 GHz: 1 ns is one cycle
  reg sleep = 0;
  wire long_sleep = (MODE == 0) || (MODE == 4);
  wire run, clk_en, ram_ret, core_iso, save, restore, rst_n, core_sw, bpa_sw, kept, core_ack, bpa_ack;
  wire [31:0] cmv, amv; integer core_mv, bpa_mv; always @* begin core_mv = cmv; bpa_mv = amv; end
  rail u_swc (clk, core_sw, cmv, core_ack);
  rail u_swa (clk, bpa_sw,  amv, bpa_ack);

  // The program: four branches in a loop. Every one follows a fixed pattern.
  integer n = 0, bubble = 0;
  wire [1:0] id = n % 4; integer k; reg taken;
  always @* begin
    k = n / 4;
    case (id)
      0: taken = (k % 3) != 2;                // inner loop of three
      1: taken = k % 2;                       // every second time
      2: taken = ((k % 3) == 2) ^ (k % 2);    // depends on the two before it
      3: taken = (k % 4) != 0;
    endcase
  end
  reg q; initial q = 1; always @(clk or clk_en) if (!clk) q = clk_en;
  wire gclk = clk & q;
  wire valid = run && rst_n && !core_iso && (bubble == 0);
  wire guess, ready, wrong; wire [7:0] hist;
  bpu #(.KEEP_HIST(MODE != 2), .SWEEP_ALWAYS(MODE == 3), .SWEEP_NEVER(MODE == 4)) u_bpu (
    .gclk(gclk), .rst_n(rst_n), .ok(core_mv >= 700), .vdda_ok(bpa_mv >= 500), .ram_ret(ram_ret),
    .save(save), .restore(restore), .kept(kept), .valid(valid), .taken(taken), .pc({2'b00, id}),
    .guess(guess), .ready(ready), .wrong(wrong), .hist(hist));
  reg last = 0; always @(posedge clk) last <= valid;
  wire drained = !last && !valid;
  bp_psm u_psm (clk, sleep, long_sleep, drained, core_ack, bpa_ack,
                run, clk_en, ram_ret, core_iso, save, restore, rst_n, core_sw, bpa_sw, kept);
  always @(posedge gclk) begin
    if (valid) begin n <= n + 1; if (guess !== taken) bubble <= PENALTY; end
    else if (bubble > 0) bubble <= bubble - 1;
  end

  // Scoring: wrong guesses and cycles
  integer w_before = 0, w_after = 0, n_wake = 0, t_wake = 0, t_256 = 0, x_seen = 0;
  integer block_wrong = 0, wrong_per_32 = 0, unswept = 0;
  localparam WARM = 1024;
  always @(posedge clk) begin
    if (valid && guess !== taken) begin
      if (n >= WARM - 256 && n < WARM) w_before = w_before + 1;
      if (n >= n_wake && n_wake > 0 && n < n_wake + 256) w_after = w_after + 1;
    end
    if (valid && guess === 1'bx) x_seen = x_seen + 1;
    if (valid) begin
      if (n % 32 == 31) begin wrong_per_32 <= block_wrong + (guess !== taken); block_wrong = 0; end
      else block_wrong = block_wrong + (guess !== taken);
    end
    if (n_wake > 0 && t_256 == 0 && n == n_wake + 256) t_256 = $time - t_wake;
  end
  initial begin
    $dumpfile("dump.vcd"); $dumpvars(0, tb);
    wait (n == WARM); sleep = 1; wait (!core_ack); #60 n_wake = n; sleep = 0; t_wake = $time;
    wait (n == n_wake + 560);
    $display("MODE=%0d  wrong guesses in 256 branches: before %0d, after %0d. Cycles from wake-up to branch 256: %0d. X guesses: %0d",
             MODE, w_before, w_after, t_256, x_seen);
    $display("%s", (MODE == 3 && w_after > 2 * w_before + 8) || x_seen ? "BUG VISIBLE" : "as expected");
    $finish;
  end
  initial #40000 begin $display("timeout n=%0d", n); $finish; end
endmodule
