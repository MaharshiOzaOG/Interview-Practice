// ============================================================
// Example 6 testbench : quick self-checks for the solutions
// ============================================================
module tb;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0;

  // C1
  logic srst_n;
  reset_sync u_rs (.clk, .arst_n(rst_n), .srst_n);
  // C2
  logic tick;
  clk_en_div #(.N(4)) u_div (.clk, .rst_n, .tick);
  // C3
  logic [7:0] temp = 50; logic hot;
  hyst_cmp u_h (.clk, .rst_n, .temp, .hot);
  // C4
  logic [3:0][2:0] vote; logic [3:0] active; logic [2:0] level;
  vote_agg u_v (.vote, .active, .level);
  // C5
  logic vld = 0; logic [11:0] sample = 0, avg;
  ewma_power u_e (.clk, .rst_n, .vld, .sample, .avg);

  // C7
  logic clk_div3;
  div3_50 u_d3 (.clk, .rst_n, .clk_div3);
  realtime t_r, t_f, hi, per;
  always @(posedge clk_div3) begin per = $realtime - t_r; t_r = $realtime; end
  always @(negedge clk_div3) begin hi  = $realtime - t_r; t_f = $realtime; end
  // C8
  logic gclk_r; logic vdd_r = 1, save_r = 0, rest_r = 0, en_r = 1; logic [7:0] d_r = 0, q_r;
  assign gclk_r = clk & en_r;
  ret_dff #(8) u_rf (.clk(gclk_r), .rst_n, .vdd_on(vdd_r), .save(save_r), .restore(rest_r), .d(d_r), .q(q_r));

  task automatic expect_eq(string what, int got, int exp);
    if (got != exp) begin errors++; $error("%s: got %0d exp %0d", what, got, exp); end
    else $display("  PASS %-34s = %0d", what, got);
  endtask

  initial begin
    // C1: reset releases 2 clocks after rst_n rises
    @(negedge clk); rst_n = 1;
    expect_eq("C1 srst_n right after release", srst_n, 0);
    @(posedge clk); @(posedge clk); #1;
    expect_eq("C1 srst_n after 2 clocks", srst_n, 1);

    // C2: count ticks in 40 cycles -> 10
    begin : c2
      int n;
      n = 0;
      repeat (40) begin @(posedge clk); #1; n += tick; end
      expect_eq("C2 ticks in 40 cycles (N=4)", n, 10);
    end : c2

    // C3: 94 -> not hot, 96 -> hot, 90 -> still hot, 84 -> cool
    @(negedge clk) temp = 94; @(negedge clk); expect_eq("C3 at 94", hot, 0);
    @(negedge clk) temp = 96; @(negedge clk); expect_eq("C3 at 96", hot, 1);
    @(negedge clk) temp = 90; @(negedge clk); expect_eq("C3 at 90 (hysteresis)", hot, 1);
    @(negedge clk) temp = 84; @(negedge clk); expect_eq("C3 at 84", hot, 0);

    // C4
    vote = {3'd1, 3'd6, 3'd3, 3'd2}; active = 4'b1111; #1;
    expect_eq("C4 max of all", level, 6);
    active = 4'b1011; #1;
    expect_eq("C4 client 2 inactive", level, 3);

    // C5: constant input 800 -> average converges to ~800
    @(negedge clk) begin vld = 1; sample = 800; end
    repeat (80) @(negedge clk);
    vld = 0;
    // note: truncation in (diff >>> K) leaves a small steady-state error
    if (avg < 790 || avg > 800) begin errors++; $error("C5 avg=%0d", avg); end
    else $display("  PASS %-34s = %0d", "C5 EWMA converged (target 800)", avg);

    // C7: period 30 ns, high 15 ns
    expect_eq("C7 div3 period (ns)", int'(per), 30);
    expect_eq("C7 div3 high time (ns)", int'(hi), 15);

    // C8: load 5A, gate clock, save, power off, power on, restore
    @(negedge clk) d_r = 8'h5A; @(negedge clk) en_r = 0;
    save_r = 1; @(negedge clk) save_r = 0;
    vdd_r = 0; @(negedge clk);
    if (!$isunknown(q_r)) $display("  NOTE C8: 2-state simulator, X not visible");
    vdd_r = 1; @(negedge clk); rest_r = 1; @(negedge clk); rest_r = 0;
    expect_eq("C8 retained value", q_r, 8'h5A);

    if (errors == 0) $display(" TEST PASSED"); else $display(" TEST FAILED: %0d", errors);
    $finish;
  end
endmodule
