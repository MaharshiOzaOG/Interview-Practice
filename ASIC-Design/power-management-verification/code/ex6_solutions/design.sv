// ============================================================
// Example 6 : Short interview-style solutions (all synthesizable)
//   Q-C1  reset_sync        : async assert, sync de-assert
//   Q-C2  clk_en_div        : divide-by-N using a clock ENABLE (no new clock)
//   Q-C3  hyst_cmp          : thermal trip with hysteresis
//   Q-C4  vote_agg          : power/perf vote aggregation (max of clients)
//   Q-C5  ewma_power        : exponential moving average power estimator
//   Q-C6  pa_checker        : bind-able power-aware assertion checker
//   Q-C7  div3_50           : divide-by-3 clock with 50% duty cycle
//   Q-C8  ret_dff           : one retention flop (main flop + AON balloon latch)
// ============================================================

// ---------- Q-C1: reset synchronizer ----------
// Used for every domain that powers up: reset goes in asynchronously
// (works even with no clock), comes out synchronously (no metastability
// / recovery-removal violations on the flops it feeds).
module reset_sync (
  input  logic clk, arst_n,
  output logic srst_n
);
  logic r1;
  always_ff @(posedge clk or negedge arst_n)
    if (!arst_n) {srst_n, r1} <= 2'b00;
    else         {srst_n, r1} <= {r1, 1'b1};
endmodule

// ---------- Q-C2: divide-by-N with a clock enable ----------
// Preferred over making a divided clock: one clock tree, STA stays simple,
// and the enable can feed an ICG if you really want to save clock power.
module clk_en_div #(parameter int N = 4) (
  input  logic clk, rst_n,
  output logic tick            // 1 cycle high every N cycles
);
  logic [$clog2(N)-1:0] cnt;
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)            cnt <= '0;
    else if (cnt == N-1)   cnt <= '0;
    else                   cnt <= cnt + 1'b1;
  assign tick = (cnt == N-1);
endmodule

// ---------- Q-C3: hysteresis comparator ----------
// Trip when temp >= T_HI, clear only when temp <= T_LO.
// Without hysteresis a noisy sensor near the threshold makes the
// throttle chatter on/off every sample.
module hyst_cmp #(parameter int T_HI = 95, T_LO = 85) (
  input  logic       clk, rst_n,
  input  logic [7:0] temp,
  output logic       hot
);
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)              hot <= 1'b0;
    else if (temp >= T_HI)   hot <= 1'b1;
    else if (temp <= T_LO)   hot <= 1'b0;
endmodule

// ---------- Q-C4: vote aggregation ----------
// N clients each vote for a performance/voltage level. The shared rail
// must satisfy the MOST demanding client -> take the max. (This is the idea
// behind shared-rail resource managers on mobile SoCs.)
module vote_agg #(parameter int N = 4, W = 3) (
  input  logic [N-1:0][W-1:0] vote,
  input  logic [N-1:0]        active,      // client cares at all?
  output logic [W-1:0]        level
);
  always_comb begin
    level = '0;
    for (int i = 0; i < N; i++)
      if (active[i] && vote[i] > level) level = vote[i];
  end
endmodule

// ---------- Q-C5: EWMA power estimator ----------
// avg_new = avg + (sample - avg) / 2^K   -> only shifts and adds, no divider
module ewma_power #(parameter int W = 12, K = 3) (
  input  logic         clk, rst_n, vld,
  input  logic [W-1:0] sample,
  output logic [W-1:0] avg
);
  logic signed [W+1:0] diff;
  assign diff = $signed({2'b00, sample}) - $signed({2'b00, avg});
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)   avg <= '0;
    else if (vld) avg <= W'($signed({2'b00, avg}) + (diff >>> K));
endmodule

// ---------- Q-C6: power-aware checker (bind it onto any PMU) ----------
module pa_checker (
  input logic clk, rst_n,
  input logic pwr_good,     // domain supply OK
  input logic iso_en, clk_en, save, restore, dom_rst_n
);
  // isolation must cover the whole "unpowered" window
  a_iso:     assert property (@(posedge clk) disable iff (!rst_n)
                 !pwr_good |-> iso_en);
  // clocks must be off whenever the supply is not good
  a_clk:     assert property (@(posedge clk) disable iff (!rst_n)
                 !pwr_good |-> !clk_en);
  // save happens while still powered, restore only once powered
  a_save:    assert property (@(posedge clk) disable iff (!rst_n)
                 save |-> pwr_good && !clk_en);
  a_restore: assert property (@(posedge clk) disable iff (!rst_n)
                 restore |-> pwr_good && !clk_en);
  // the domain reset must be asserted before the supply goes away
  a_rst:     assert property (@(posedge clk) disable iff (!rst_n)
                 $fell(pwr_good) |-> !dom_rst_n);
  // coverage: we actually saw a full off/on cycle
  c_cycle:   cover property (@(posedge clk) disable iff (!rst_n)
                 $fell(pwr_good) ##[1:$] $rose(pwr_good));
endmodule
// Usage (no RTL edits needed):
//   bind pg_top pa_checker u_pa (.clk(clk), .rst_n(rst_n), .pwr_good(vdd_on),
//        .iso_en(iso_en), .clk_en(clk_en), .save(save), .restore(restore),
//        .dom_rst_n(dom_rst_n));

// ---------- Q-C7: divide-by-3, 50% duty ----------
// A posedge counter gives a 1/3-duty pulse; a copy delayed by half a
// cycle on the negedge, ORed in, stretches it to exactly 1.5 cycles.
module div3_50 (
  input  logic clk, rst_n,
  output logic clk_div3
);
  logic [1:0] cnt;
  logic       p, n;
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)          cnt <= '0;
    else if (cnt == 2)   cnt <= '0;
    else                 cnt <= cnt + 1'b1;
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) p <= 1'b0; else p <= (cnt == 2);     // high 1 cycle in 3
  always_ff @(negedge clk or negedge rst_n)
    if (!rst_n) n <= 1'b0; else n <= p;              // same, half a cycle later
  assign clk_div3 = p | n;                           // 1.5 cycles high
endmodule

// ---------- Q-C8: retention flop ----------
// Main flop lives in the switchable domain; the shadow (balloon) latch lives
// on the always-on supply. Restore has priority; vdd_on = 0 corrupts the main flop.
module ret_dff #(parameter int W = 8) (
  input  logic         clk, rst_n,
  input  logic         vdd_on,           // switchable supply (emulated)
  input  logic         save, restore,    // from the PMU (clock is stopped)
  input  logic [W-1:0] d,
  output logic [W-1:0] q
);
  logic [W-1:0] shadow;                  // always-on
  always_latch if (save) shadow = q;     // transparent while save = 1
  always @(posedge clk or negedge rst_n or posedge restore
           or negedge vdd_on or posedge vdd_on)
    if      (!vdd_on) q <= 'x;
    else if (restore) q <= shadow;
    else if (!rst_n)  q <= '0;
    else              q <= d;
endmodule
