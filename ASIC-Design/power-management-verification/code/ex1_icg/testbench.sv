// ============================================================
// Example 1 testbench : AND-gate glitch vs ICG + checks
// EDA Playground: any simulator, tick "Open EPWave after run"
// ============================================================
module tb;
  logic clk = 0, rst_n = 0, en = 0, test_en = 0;
  logic gclk_bad, gclk_icg;
  logic [7:0] count;
  int   bad_glitches = 0, icg_glitches = 0;
  logic clk_d;            // clk delayed by 1 time unit

  always #5 clk = ~clk;   // 100 MHz, edges at 5,10,15,...

  bad_gate      u_bad (.clk(clk), .en(en), .gclk(gclk_bad));
  icg_cell      u_icg (.clk(clk), .en(en), .test_en(test_en), .gclk(gclk_icg));
  gated_counter u_cnt (.clk(clk), .rst_n(rst_n), .count_en(en),
                       .test_en(test_en), .count(count));

  // clk_d still holds the OLD clk value during the time step where clk changes
  assign #1 clk_d = clk;

  // ---------- Check 1: a gated clock may only change when clk changes ----------
  // Legal rise: clk just rose (clk=1, clk_d=0). Legal fall: clk just fell.
  // Any other edge of gclk is a glitch.
  always @(posedge gclk_bad) if (!(clk && !clk_d)) bad_glitches++;
  always @(negedge gclk_bad) if (!(!clk && clk_d)) bad_glitches++;

  always @(posedge gclk_icg) if (!(clk && !clk_d)) begin
    icg_glitches++; $error("[%0t] ICG glitch (rise)", $time);
  end
  always @(negedge gclk_icg) if (!(!clk && clk_d)) begin
    icg_glitches++; $error("[%0t] ICG glitch (fall)", $time);
  end

  // ---------- Check 2: enable sampled low at negedge -> no pulse next high phase ----
  logic en_at_neg = 0;
  always @(negedge clk) en_at_neg <= en | test_en;
  always @(posedge clk) begin
    #1;
    if (rst_n && !en_at_neg && gclk_icg)
      $error("[%0t] gclk pulsed while disabled", $time);
  end

  // ---------- Check 3: concurrent SVA - counter frozen while gated ----------
  // (sampled on the free-running clock)
  a_frozen: assert property (@(posedge clk) disable iff (!rst_n)
                             (!en_at_neg) |=> $stable(count))
            else $error("count moved while clock gated");

  // ---------- Stimulus ----------
  initial begin
    $dumpfile("dump.vcd"); $dumpvars(0, tb);
    #12 rst_n = 1;

    // Phase A: en changes in the MIDDLE of clk-high -> AND gate glitches
    @(posedge clk); #2 en = 1;
    repeat (3) @(posedge clk);
    #2 en = 0;
    @(posedge clk); #2 en = 1;
    @(posedge clk); #3 en = 0;
    repeat (3) @(posedge clk);

    // Phase B: clean enable from the falling edge (how real logic drives it)
    @(negedge clk) en = 1;
    repeat (5) @(posedge clk);
    @(negedge clk) en = 0;
    repeat (3) @(posedge clk);

    // Phase C: scan mode - test_en forces the clock on even with en = 0
    @(negedge clk) test_en = 1;
    repeat (3) @(posedge clk);
    @(negedge clk) test_en = 0;
    repeat (3) @(posedge clk);

    $display("--------------------------------------------");
    $display(" AND-gate glitches : %0d  (expected > 0)", bad_glitches);
    $display(" ICG glitches      : %0d  (expected 0)",   icg_glitches);
    $display(" Final count       : %0d", count);
    $display("--------------------------------------------");
    $finish;
  end
endmodule
