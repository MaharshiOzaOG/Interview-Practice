// ============================================================
// Example 7 : interview snippets - SVA, covergroups, constraints
// (compiles and runs stand-alone; drives a few toy signals)
// ============================================================

// ---------------- S: power-management SVA library ----------------
module pm_sva (
  input logic       clk, rst_n,
  input logic       pwr_down_req, clk_en, iso_en, save, sw_en, sw_ack,
  input logic [1:0] f_lvl, v_lvl,          // DVFS: applied freq / voltage level
  input logic       droop, core_clk_en,
  input logic       req, ack,
  input logic [7:0] iso_bus
);
  default clocking cb @(posedge clk); endclocking
  default disable iff (!rst_n);

  // S1: isolation must be on within 5 cycles of a power-down request
  a_s1: assert property (pwr_down_req |-> ##[1:5] iso_en);

  // S2: full power-down ORDER: clock off, then iso on, then save, then switch off
  a_s2: assert property ($fell(clk_en) |-> ##[1:$] $rose(iso_en)
                                         ##[1:$] save
                                         ##[1:$] $fell(sw_en));

  // S3: switch must not be turned off unless isolation is already on
  a_s3: assert property ($fell(sw_en) |-> iso_en);

  // S4: DVFS invariant + "voltage first when going up"
  a_s4a: assert property (f_lvl <= v_lvl);
  a_s4b: assert property ((f_lvl > $past(f_lvl)) |-> (v_lvl >= f_lvl));

  // S5: droop response latency: clock blocked in the same or next 2 cycles
  a_s5: assert property (droop |-> ##[0:2] !core_clk_en);

  // S6: 4-phase handshake: req holds until ack; ack drops within 3 cycles of req
  a_s6a: assert property ($rose(req) |-> req throughout ack[->1]);
  a_s6b: assert property ($fell(req) |-> ##[0:3] !ack);

  // S7: no X ever escapes isolation
  a_s7: assert property (!$isunknown(iso_bus));

  // Cover: a complete down sequence actually happened
  c_down: cover property ($fell(clk_en) ##[1:$] $fell(sw_en) ##[1:$] sw_ack == 0);
endmodule

// ---------------- C: covergroup for OPP transitions ----------------
class opp_cov;
  logic [1:0] prev_opp, cur_opp;
  covergroup cg;
    cp_from : coverpoint prev_opp;
    cp_to   : coverpoint cur_opp;
    x_tr    : cross cp_from, cp_to {
      ignore_bins same = x_tr with (cp_from == cp_to);   // not a transition
    }
    // direction bins
    cp_dir  : coverpoint int'(cur_opp) - int'(prev_opp) {
      bins up_1   = {1};
      bins up_big = {[2:3]};
      bins dn_1   = {-1};
      bins dn_big = {[-3:-2]};
    }
  endgroup
  function new(); cg = new(); endfunction
  function void sample(logic [1:0] from, to);
    prev_opp = from; cur_opp = to; cg.sample();
  endfunction
endclass

// ---------------- R: constrained-random stimulus ----------------
class opp_req_seq;
  rand bit [1:0] opp[10];
  // every request is a real change
  constraint c_change { foreach (opp[i]) if (i > 0) opp[i] != opp[i-1]; }
  // at least two turbo (OPP 3) requests to stress the highest voltage
  constraint c_turbo  { opp.sum() with (int'(item == 2'd3)) >= 2; }
  // start from an extreme
  constraint c_first  { opp[0] dist {2'd0 := 1, 2'd3 := 1}; }
endclass

class temp_stim #(int T_HI = 95, T_LO = 85);
  rand int unsigned t;
  // concentrate on the threshold edges (+-1) - where off-by-one bugs live
  constraint c_t { t dist { [T_HI-1:T_HI+1] :/ 40,
                            [T_LO-1:T_LO+1] :/ 40,
                            [0:150]         :/ 20 }; }
endclass

// ---------------- tiny driver to exercise everything ----------------
module tb;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  logic pwr_down_req = 0, clk_en = 1, iso_en = 0, save = 0, sw_en = 1, sw_ack = 1;
  logic [1:0] f_lvl = 0, v_lvl = 0;
  logic droop = 0, core_clk_en = 1, req = 0, ack = 0;
  logic [7:0] iso_bus = 0;

  pm_sva u_sva (.*);

  initial begin
    opp_cov     cov = new();
    opp_req_seq rs  = new();
    temp_stim #(95, 85) ts = new();
    int near = 0;

    repeat (2) @(negedge clk); rst_n = 1;

    // legal power-down sequence
    @(negedge clk) pwr_down_req = 1;
    @(negedge clk) begin pwr_down_req = 0; clk_en = 0; end
    @(negedge clk) iso_en = 1;
    @(negedge clk) save = 1;
    @(negedge clk) save = 0;
    @(negedge clk) sw_en = 0;
    @(negedge clk) sw_ack = 0;
    // legal DVFS up (voltage first) and down (frequency first)
    @(negedge clk) v_lvl = 2;
    @(negedge clk) f_lvl = 2;
    @(negedge clk) f_lvl = 1;
    @(negedge clk) v_lvl = 1;
    // droop
    @(negedge clk) begin droop = 1; core_clk_en = 0; end
    @(negedge clk) begin droop = 0; core_clk_en = 1; end
    // handshake
    @(negedge clk) req = 1;
    repeat (2) @(negedge clk);
    ack = 1; @(negedge clk) req = 0; @(negedge clk) ack = 0;
    repeat (3) @(negedge clk);

    // constraints + coverage
    repeat (20) begin
      if (!rs.randomize()) $error("rand failed");
      for (int i = 1; i < 10; i++) begin
        if (rs.opp[i] == rs.opp[i-1]) $error("c_change violated");
        cov.sample(rs.opp[i-1], rs.opp[i]);
      end
    end
    $display("OPP transition coverage = %0.1f%%", cov.cg.get_coverage());

    repeat (200) begin
      if (!ts.randomize()) $error("rand failed");
      if ((ts.t >= 84 && ts.t <= 86) || (ts.t >= 94 && ts.t <= 96)) near++;
    end
    $display("temp samples near thresholds: %0d / 200 (expect ~160)", near);
    $display("DONE");
    $finish;
  end
endmodule
