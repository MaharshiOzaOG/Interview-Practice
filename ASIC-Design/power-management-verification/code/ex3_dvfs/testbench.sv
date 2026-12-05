// ============================================================
// Example 3 testbench : DVFS sequencing + glitch-free clock checks
// Recommended EDA Playground tool: Aldec Riviera-PRO or Synopsys VCS
// ============================================================
`timescale 1ns/1ps
module tb;
  logic xo = 0, rst_n = 0, opp_req = 0;
  logic [1:0] opp_target = 0, cur_opp, v_actual;
  logic busy, done, core_clk;
  int errors = 0;

  always #26.042 xo = ~xo;                     // 19.2 MHz crystal (XO)

  dvfs_top dut (.xo_clk(xo), .rst_n, .opp_req, .opp_target, .busy, .done,
                .cur_opp, .core_clk, .v_actual);

  // ----------------------------------------------------------
  // What frequency level is REALLY reaching the core right now?
  //   on XO  -> treat as below OPP0 (always safe)
  //   on PLL -> the PLL's programmed level
  // ----------------------------------------------------------
  logic [1:0] f_applied;
  logic       on_pll_now;
  assign on_pll_now = dut.u_mux.on_clk1;
  assign f_applied  = on_pll_now ? dut.u_pll.fsel_q : 2'd0;

  // C1 (the DVFS golden rule): never run faster than the voltage supports
  //    Checked on every PLL edge, i.e. "all the time" the core is clocked
  always @(posedge core_clk)
    if (rst_n && on_pll_now && f_applied > v_actual) begin
      errors++;
      if (errors <= 3)   // print the first few only
        $error("[%0t] C1: freq level %0d > voltage level %0d !", $time, f_applied, v_actual);
    end

  // C2: never switch the mux to the PLL unless it is locked
  a_lock_before_switch: assert property (@(posedge xo) disable iff (!rst_n)
      $rose(dut.u_ctrl.clk_sel) |-> dut.u_pll.lock)
    else $error("C2: switched to unlocked PLL");

  // C3: never re-lock the PLL while it is the active clock
  a_relock_on_safe: assert property (@(posedge xo) disable iff (!rst_n)
      dut.u_ctrl.pll_relock |-> !dut.u_ctrl.on_pll)
    else $error("C3: PLL relocked while driving the core");

  // C4: glitch check - no high/low pulse on core_clk narrower than the
  //     fastest legal half period (0.333 ns) minus some margin
  realtime t_last = 0;
  always @(core_clk) begin
    if (rst_n && $realtime > 0 && ($realtime - t_last) < 0.30) begin
      errors++;
      $error("[%0t] C4: glitch on core_clk (pulse %0.3f ns)", $time, $realtime - t_last);
    end
    t_last = $realtime;
  end

  // Frequency meter: count core_clk edges over 1 us
  task automatic measure_freq();
    int n = 0;
    fork
      forever @(posedge core_clk) n++;
      #1000;
    join_any
    disable fork;
    $display("   core_clk measured ~%0d MHz  (OPP=%0d, V level=%0d)",
             n, cur_opp, v_actual);
  endtask

  task automatic set_opp(input logic [1:0] o);
    @(negedge xo); opp_req = 1; opp_target = o;
    @(negedge xo); opp_req = 0;
    @(posedge done);
    @(negedge xo);
    $display("[%0t] OPP -> %0d done", $time, o);
    if (cur_opp !== o) begin errors++; $error("cur_opp=%0d exp %0d", cur_opp, o); end
    measure_freq();
  endtask

  initial begin
    $timeformat(-9, 1, " ns", 10);
    $dumpfile("dump.vcd"); $dumpvars(0, tb);
    repeat (3) @(negedge xo); rst_n = 1;
    // After reset the core runs on the XO (safe clock) and cur_opp = 0

    set_opp(2'd3);   // UP   : V first, then F
    set_opp(2'd1);   // DOWN : F first, then V
    set_opp(2'd2);   // UP
    set_opp(2'd0);   // DOWN
    set_opp(2'd3);

    $display("==============================================");
    if (errors == 0) $display(" TEST PASSED");
    else             $display(" TEST FAILED: %0d errors", errors);
    $display("==============================================");
    $finish;
  end

  initial begin #500000; $fatal(1, "timeout"); end
endmodule
