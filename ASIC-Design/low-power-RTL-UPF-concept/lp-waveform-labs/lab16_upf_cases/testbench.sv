`timescale 1ns/1ps
// Lab 16 testbench - 14 broken waveforms and one healthy one.
// Set CASE (0 to 14) and FIX (0 = with the bug, 1 = repaired), run, open the waves.
//   0 healthy sleep and wake     5 slow mode only          10 the half pulse
//   1 the memory that forgot     6 the L2 with amnesia     11 the clock that never came back
//   2 the eager acknowledge      7 two empty registers     12 the stale power-good
//   3 the ghost request          8 the row nobody listed   13 the twins
//   4 the core that cannot sleep 9 the U-turn              14 three bugs, one waveform
module tb;
  parameter CASE = 0;
  parameter FIX  = 0;
  reg clk = 1'b0;
  always #5 clk = ~clk;
  generate
    case (CASE)
      0:  w00_healthy          c (clk);
      1:  w01_sram   #(FIX)    c (clk);
      2:  w02_ack    #(FIX)    c (clk);
      3:  w03_order  #(FIX)    c (clk);
      4:  w04_clamp  #(FIX)    c (clk);
      5:  w05_level  #(FIX)    c (clk);
      6:  w06_reset  #(FIX)    c (clk);
      7:  w07_retain #(FIX)    c (clk);
      8:  w08_row    #(FIX)    c (clk);
      9:  w09_uturn  #(FIX)    c (clk);
      10: w10_pulse  #(FIX)    c (clk);
      11: w11_stuck  #(FIX)    c (clk);
      12: w12_pgood  #(FIX)    c (clk);
      13: w13_twins  #(FIX)    c (clk);
      14: w14_three  #(FIX)    c (clk);
    endcase
  endgenerate
  initial if (CASE < 0 || CASE > 14) begin $display("CASE must be 0 to 14"); $finish; end
  initial begin $dumpfile("dump.vcd"); $dumpvars(0, tb); $display("CASE=%0d FIX=%0d", CASE, FIX); end
endmodule

// ---------------------------------------------------------------- 0
// The reference: one correct sleep and wake.
module w00_healthy (input wire clk);
  reg sleep = 0;
  wire clk_en, iso, save, restore, core_rst_n, core_sw, core_ack, gclk, core_req, l2_req;
  wire [3:0] st; wire [7:0] hist, keep; integer core_mv; wire [31:0] mv;
  always @* core_mv = mv;
  psm_core u_psm (clk, sleep, core_ack, clk_en, iso, save, restore, core_rst_n, core_sw, st);
  rail     u_sw  (.clk(clk), .on(core_sw), .mv(mv), .ack(core_ack));
  wire ok = core_mv >= 700;
  icg      u_icg (clk, clk_en, gclk);
  core_m   u_core(gclk, core_rst_n, ok, save, restore, 1'b1, core_req, hist, keep);
  iso_cell u_iso (core_req, iso, l2_req);
  reg [7:0] saved; integer xs = 0;
  always @(negedge clk) if (l2_req === 1'bx) xs = xs + 1;
  always @(posedge save) saved = hist;
  initial begin
    #52 sleep = 1; #180 sleep = 0; #158;
    $display("X cycles at the L2: %0d, saved %h, restored %h -> %s", xs, saved, keep,
             (xs == 0 && hist > saved) ? "PASS" : "FAIL"); $finish;
  end
endmodule

// ---------------------------------------------------------------- 1
// SRAM with two power pins: periphery (VDDP) and bit cells (VDDA).
// BUG: connect_supply_net VDD_CORE_SW -ports {u_core/u_ram/VDDA}
module w01_sram #(parameter FIX = 0) (input wire clk);
  reg core_sw = 1, ram_ds = 0, rd = 0; wire [31:0] mv; wire core_ack;
  integer core_mv, vddp_mv, vdda_mv;
  rail u_sw (.clk(clk), .on(core_sw), .mv(mv), .ack(core_ack));
  always @* begin core_mv = mv; vddp_mv = mv; vdda_mv = FIX ? 800 : mv; end
  reg [7:0] cell_word = 8'hC7, ram_q = 8'h00;     // one word of the predictor table
  always @(vdda_mv) if (vdda_mv < 500) cell_word = 8'hxx;
  always @(posedge clk or vddp_mv)
    if (vddp_mv < 700) ram_q <= 8'hxx; else if (ram_ds) ram_q <= 8'h00; else if (rd) ram_q <= cell_word;
  initial begin
    #12 rd = 1; #10 rd = 0;
    #20 ram_ds = 1; #20 core_sw = 0; #100 core_sw = 1;
    wait (core_ack); #22 ram_ds = 0; #30 rd = 1; #10 rd = 0; #38;
    $display("word read after wake-up: %h -> %s", ram_q, ram_q === 8'hC7 ? "PASS" : "FAIL"); $finish;
  end
endmodule

// ---------------------------------------------------------------- 2
// Two-stage switch. The weak stage charges slowly, the main stage finishes.
// BUG: -ack_port {ack u_psm/core_ack {pr}}   the weak stage alone answers
module w02_ack #(parameter FIX = 0) (input wire clk);
  reg sw_weak = 0, sw_main = 0, restore = 0, clk_en = 0, core_rst_n = 0, core_iso = 1;
  integer core_mv = 0; reg core_ack = 0;
  always @(posedge clk) begin
    if (sw_main && core_mv + 200 >= 800) core_mv <= 800; else if (sw_main) core_mv <= core_mv + 200;
    else if (sw_weak) core_mv <= core_mv + 30;
    core_ack <= FIX ? (sw_weak && sw_main && core_mv >= 600) : sw_weak;
  end
  wire ok = core_mv >= 700; wire gclk, core_req, l2_req; wire [7:0] hist, keep;
  icg u_icg (clk, clk_en, gclk);
  core_m u_core (gclk, core_rst_n, ok, 1'b0, restore, 1'b1, core_req, hist, keep);
  iso_cell u_iso (core_req, core_iso, l2_req);
  initial begin u_core.keep = 8'h2A; u_core.hist = 8'hxx; u_core.req = 1'bx; end
  integer st = 0;
  always @(posedge clk) begin
    restore <= 0;
    case (st)
      2: begin sw_weak <= 1; st <= 3; end
      3, 4, 5, 6: st <= st + 1;
      7: begin sw_main <= 1; st <= 8; end
      8: if (core_ack) begin restore <= 1; st <= 9; end
      9: st <= 10;
      10: begin clk_en <= 1; st <= 11; end
      11: begin core_rst_n <= 1; st <= 12; end
      12: begin core_iso <= 0; st <= 13; end
      13: ;
      default: st <= st + 1;
    endcase
  end
  initial begin #230 $display("history after wake-up: %h (saved 2a) -> %s", hist, (^hist === 1'bx) ? "FAIL" : "PASS"); $finish; end
endmodule

// ---------------------------------------------------------------- 3
// A = L2 (on first, off last), B = core (on last, off first).
// BUG: set_isolation iso_core -domain PD_CORE -applies_to inputs
module w03_order #(parameter FIX = 0) (input wire clk);
  reg core_sleep = 0, l2_sw = 1; wire core_ack, l2_ack; wire [31:0] cmv, lmv; integer core_mv, l2_mv;
  always @* begin core_mv = cmv; l2_mv = lmv; end
  wire clk_en, core_iso, save, restore, core_rst_n, core_sw, gclk, core_req, l2_req; wire [3:0] st; wire [7:0] hist, keep;
  psm_core u_psm (clk, core_sleep, core_ack, clk_en, core_iso, save, restore, core_rst_n, core_sw, st);
  rail u_swc (.clk(clk), .on(core_sw), .mv(cmv), .ack(core_ack));
  rail u_swl (.clk(clk), .on(l2_sw),   .mv(lmv), .ack(l2_ack));
  icg  u_icg (clk, clk_en, gclk);
  core_m u_core (gclk, core_rst_n, core_mv >= 700, save, restore, 1'b1, core_req, hist, keep);
  generate if (FIX) iso_cell u_iso (core_req, core_iso, l2_req); else assign l2_req = core_req; endgenerate
  reg [3:0] l2_count = 0;                       // requests the L2 has accepted
  always @(posedge clk or negedge l2_ack) if (l2_mv < 700) l2_count <= 4'hx; else if (!l2_ack) l2_count <= 0; else l2_count <= l2_count + l2_req;
  integer bad = 0;
  always @(negedge clk) if (l2_mv >= 700 && l2_req === 1'bx) bad = bad + 1;
  initial begin
    #62 core_sleep = 1; #180 l2_sw = 0; #60 l2_sw = 1; #60 core_sleep = 0; #0 u_core.keep = 8'h2A; #150;
    $display("cycles with an unknown request at a powered L2: %0d -> %s", bad, bad ? "FAIL" : "PASS"); $finish;
  end
endmodule

// ---------------------------------------------------------------- 4
// The core's active-low interrupt goes to the always-on top. The top wakes the core on it.
// BUG: one rule for all outputs, -clamp_value 0, so irq_n reads 0 (active) during sleep
module w04_clamp #(parameter FIX = 0) (input wire clk);
  reg sleep = 0, timer_irq = 0; wire core_ack; wire [31:0] mv; integer core_mv; always @* core_mv = mv;
  wire clk_en, core_iso, save, restore, core_rst_n, core_sw; wire [3:0] st;
  psm_core u_psm (clk, sleep, core_ack, clk_en, core_iso, save, restore, core_rst_n, core_sw, st);
  rail u_sw (.clk(clk), .on(core_sw), .mv(mv), .ack(core_ack));
  wire core_irq_n = core_mv >= 700 ? 1'b1 : 1'bx;       // the core never asks for anything here
  wire top_irq_n;
  iso_cell #(.CLAMP(FIX)) u_iso (core_irq_n, core_iso, top_irq_n);
  wire wake = !top_irq_n || timer_irq;
  integer idle = 0, wakes = 0;
  always @(posedge clk) begin
    if (st == 5 && !core_ack && wake && sleep) begin sleep <= 0; wakes = wakes + 1; end
    if (st == 0 && !sleep) idle = idle + 1; else idle = 0;
    if (idle == 3) sleep <= 1;                            // software has nothing to do: sleep again
  end
  initial begin
    #460 timer_irq = 1; #40 timer_irq = 0; #120;
    $display("wake-ups: %0d (one real timer interrupt) -> %s", wakes, wakes == 1 ? "PASS" : "FAIL"); $finish;
  end
endmodule

// ---------------------------------------------------------------- 5
// A DVFS core (0.6 to 1.0 V) talks to an L2 at 0.8 V.
// BUG: set_level_shifter ls_core_out ... -rule high_to_low   (written for a core that never went below 0.8 V)
module w05_level #(parameter FIX = 0) (input wire clk);
  integer core_mv = 800, target = 800, l2_mv = 800;
  always @(posedge clk) if (core_mv < target) core_mv <= core_mv + 50; else if (core_mv > target) core_mv <= core_mv - 50;
  reg [2:0] n = 0; reg core_req = 0; wire l2_req;
  always @(posedge clk) begin n <= n + 1; core_req <= (n[1:0] == 1); end
  // high_to_low gives a shifter only for a sender above the receiver. both covers the two cases.
  wire shifter = FIX ? 1'b1 : (core_mv > l2_mv);
  ls_wire u_x (.d(core_req), .shifter(shifter), .tx_mv(core_mv), .rx_mv(l2_mv), .q(l2_req));
  reg [3:0] l2_count = 0; always @(posedge clk) l2_count <= l2_count + l2_req;
  initial begin #82 target = 1000; #130 target = 600; #178;
    $display("L2 request count: %b -> %s", l2_count, (^l2_count === 1'bx) ? "FAIL" : "PASS"); $finish; end
endmodule

// ---------------------------------------------------------------- 6
// The L2 reset is routed through the core and buffered there.
// BUG: an ordinary buffer on the core's switched supply, then the core's output isolation clamps it to 0
module w06_reset #(parameter FIX = 0) (input wire clk);
  reg core_sleep = 0, psm_l2_rst_n = 1; wire core_ack; wire [31:0] mv; integer core_mv, l2_mv = 800; always @* core_mv = mv;
  wire clk_en, core_iso, save, restore, core_rst_n, core_sw; wire [3:0] st;
  psm_core u_psm (clk, core_sleep, core_ack, clk_en, core_iso, save, restore, core_rst_n, core_sw, st);
  rail u_sw (.clk(clk), .on(core_sw), .mv(mv), .ack(core_ack));
  wire buf_out = FIX ? psm_l2_rst_n : (core_mv >= 700 ? psm_l2_rst_n : 1'bx);
  wire l2_rst_n; generate if (FIX) assign l2_rst_n = buf_out; else iso_cell u_iso (buf_out, core_iso, l2_rst_n); endgenerate
  reg [7:0] l2_lines = 8'd37;                     // valid lines in the L2
  always @(posedge clk or negedge l2_rst_n) if (!l2_rst_n) l2_lines <= 0; else if (core_sleep == 0 && l2_lines < 40 && l2_lines > 0) l2_lines <= l2_lines + 1;
  initial begin #52 core_sleep = 1; #180 core_sleep = 0; #148;
    $display("valid L2 lines: %0d -> %s", l2_lines, l2_lines ? "PASS" : "FAIL"); $finish; end
endmodule

// ---------------------------------------------------------------- 7
// Two branch-predictor registers, both read 0 after wake-up, for two different reasons.
// BUG 1: hist is retained but also has the core's (synchronous) reset, and reset wins
// BUG 2: ghr is missing from set_retention -elements
module w07_retain #(parameter FIX = 0) (input wire clk);
  reg sleep = 0; wire core_ack; wire [31:0] mv; integer core_mv; always @* core_mv = mv;
  wire clk_en, core_iso, save, restore, core_rst_n, core_sw, gclk; wire [3:0] st;
  psm_core u_psm (clk, sleep, core_ack, clk_en, core_iso, save, restore, core_rst_n, core_sw, st);
  rail u_sw (.clk(clk), .on(core_sw), .mv(mv), .ack(core_ack));
  icg  u_icg (clk, clk_en, gclk);
  wire ok = core_mv >= 700;
  reg [7:0] hist = 8'h5A, ghr = 8'hC3, keep_hist = 0, keep_ghr = 0;
  always @(posedge save) begin keep_hist <= hist; if (FIX) keep_ghr <= ghr; end
  always @(posedge gclk or negedge ok or posedge restore)
    if (!ok) hist <= 8'hxx; else if (restore) hist <= keep_hist; else if (!core_rst_n && !FIX) hist <= 0;
  always @(posedge gclk or negedge ok or posedge restore)
    if (!ok) ghr <= 8'hxx; else if (restore) begin if (FIX) ghr <= keep_ghr; end else if (!core_rst_n && !FIX) ghr <= 0;
  initial begin #42 sleep = 1; #160 sleep = 0; #148;
    $display("hist %h (want 5a), ghr %h (want c3) -> %s", hist, ghr, (hist === 8'h5A && ghr === 8'hC3) ? "PASS" : "FAIL"); $finish; end
endmodule

// ---------------------------------------------------------------- 8
// Wake-up from ALL_OFF. The L2 is bigger, so its supply rises more slowly than the core's.
// BUG: the PSM closes both switches together. The power-state table has no row {L2 off, core on}
module w08_row #(parameter FIX = 0) (input wire clk);
  reg wake = 0, l2_sw = 0, core_sw = 0; wire l2_ack, core_ack; wire [31:0] cmv, lmv; integer core_mv, l2_mv;
  always @* begin core_mv = cmv; l2_mv = lmv; end
  rail #(.UP(80),  .INIT(0)) u_swl (.clk(clk), .on(l2_sw),   .mv(lmv), .ack(l2_ack));
  rail #(.UP(400), .INIT(0)) u_swc (.clk(clk), .on(core_sw), .mv(cmv), .ack(core_ack));
  always @(posedge clk) if (wake) begin l2_sw <= 1; core_sw <= FIX ? l2_ack : 1'b1; end
  wire l2 = l2_mv >= 700, core = core_mv >= 700;
  reg [63:0] row;
  always @* case ({l2, core}) 2'b11: row = "ALL_ON"; 2'b10: row = "CORE_OFF"; 2'b00: row = "ALL_OFF"; default: row = "NO ROW"; endcase
  wire [7:0] l2_data = l2 ? 8'h9C : 8'hxx;
  reg [7:0] core_reg = 8'hxx; reg [1:0] n = 0;
  always @(posedge clk) if (!core) core_reg <= 8'hxx; else core_reg <= l2_data;
  integer bad = 0; always @(negedge clk) if (core && !l2) bad = bad + 1;
  initial begin #42 wake = 1; #228 $display("cycles in a state with no row: %0d -> %s", bad, bad ? "FAIL" : "PASS"); $finish; end
endmodule

// ---------------------------------------------------------------- 9
// An interrupt arrives just after the switches start to open.
// BUG: the PSM turns round at once and believes the old acknowledge
module w09_uturn #(parameter FIX = 0) (input wire clk);
  reg sleep = 0; wire core_ack; wire [31:0] mv; integer core_mv; always @* core_mv = mv;
  wire clk_en, core_iso, save, restore, core_rst_n, core_sw, gclk, core_req, l2_req; wire [3:0] st; wire [7:0] hist, keep;
  psm_core #(.TURN_BACK(!FIX)) u_psm (clk, sleep, core_ack, clk_en, core_iso, save, restore, core_rst_n, core_sw, st);
  rail #(.UP(100)) u_sw (.clk(clk), .on(core_sw), .mv(mv), .ack(core_ack));
  icg  u_icg (clk, clk_en, gclk);
  core_m u_core (gclk, core_rst_n, core_mv >= 700, save, restore, 1'b1, core_req, hist, keep);
  iso_cell u_iso (core_req, core_iso, l2_req);
  wire irq = !sleep;
  integer bad = 0; always @(posedge restore) if (core_mv < 700) bad = bad + 1;
  initial begin #42 sleep = 1; #60 sleep = 0; #258;
    $display("restores on a bad supply: %0d, history %h -> %s", bad, hist, (bad || ^hist === 1'bx) ? "FAIL" : "PASS"); $finish; end
endmodule

// ---------------------------------------------------------------- 10
// Slow to fast, both clocks from one PLL. BUG: a plain mux
module w10_pulse #(parameter FIX = 0) (input wire clk);
  reg clk_fast = 0, clk_slow = 0, fsel = 0; wire y_p, y_g, en_fast, en_slow, core_clk;
  always #2.5 clk_fast = ~clk_fast;
  always @(posedge clk_fast) clk_slow <= ~clk_slow;
  clk_mux_plain u_p (clk_fast, clk_slow, fsel, y_p);
  clk_mux_gf    u_g (clk_fast, clk_slow, fsel, en_fast, en_slow, y_g);
  assign core_clk = FIX ? y_g : y_p;
  realtime t0 = 0; real shortest = 99;
  always @(core_clk) begin if ($realtime > 13 && $realtime - t0 < shortest) shortest = $realtime - t0; t0 = $realtime; end
  initial begin #38.5 fsel = 1; #41.5 $display("shortest pulse: %0.1f ns (fast half period 2.5 ns) -> %s", shortest, shortest < 2.4 ? "FAIL" : "PASS"); $finish; end
endmodule

// ---------------------------------------------------------------- 11
// Two PLLs. The core moves from PLL A to PLL B, then PLL A is switched off to save power.
// BUG: PLL A is stopped before the mux has let go of it
module w11_stuck #(parameter FIX = 0) (input wire clk);
  reg pll_a = 0, pll_b = 0, pll_a_en = 1, fsel_a = 1; wire en_a, en_b, core_clk;
  always #4   pll_a = pll_a_en ? ~pll_a : 1'b0;
  always #6.5 pll_b = ~pll_b;
  clk_mux_gf #(.SYNC(1)) u_m (pll_a, pll_b, fsel_a, en_a, en_b, core_clk);
  integer edges = 0; always @(posedge core_clk) if ($time > 200) edges = edges + 1;
  initial begin
    #0.1 u_m.en_a = 1; u_m.en_b = 0; u_m.a1 = 1; u_m.a2 = 1; u_m.b1 = 0; u_m.b2 = 0;
    #60 fsel_a = 0;
    if (FIX) begin wait (!en_a && en_b); #10; end else #6;
    pll_a_en = 0;
  end
  initial begin #300 $display("core clock edges after 200 ns: %0d -> %s", edges, edges ? "PASS" : "FAIL"); $finish; end
endmodule

// ---------------------------------------------------------------- 12
// DVFS: fast needs 1000 mV. The regulator reacts 4 cycles after a command.
// BUG: power-good compares the rail with the OLD command, so for 4 cycles it answers the last question
module w12_pgood #(parameter FIX = 0) (input wire clk);
  reg want_fast = 1, fast = 1; integer cmd = 1000, cpu_mv = 1000, c1 = 1000, c2 = 1000, c3 = 1000, c4 = 1000;
  always @(posedge clk) begin
    c1 <= cmd; c2 <= c1; c3 <= c2; c4 <= c3;
    if (cpu_mv < c4) cpu_mv <= cpu_mv + 50; else if (cpu_mv > c4) cpu_mv <= cpu_mv - 50;
  end
  wire settled = (cmd == c1) && (c1 == c2) && (c2 == c3) && (c3 == c4);
  wire pgood = FIX ? (settled && cpu_mv == cmd) : (cpu_mv == c4);
  reg [1:0] st = 0;                                        // 0 fast, 1 going down, 2 slow, 3 going up
  always @(posedge clk) case (st)
    0: if (!want_fast) begin fast <= 0; st <= 1; end
    1: begin cmd <= 800; st <= 2; end
    2: if (want_fast) begin cmd <= 1000; st <= 3; end
    3: if (pgood) begin fast <= 1; st <= 0; end
  endcase
  wire too_fast = fast && cpu_mv < 950;
  integer bad = 0; always @(negedge clk) if (too_fast) bad = bad + 1;
  initial begin #42 want_fast = 0; #40 want_fast = 1; #298;
    $display("cycles at the fast clock below 950 mV: %0d -> %s", bad, bad ? "FAIL" : "PASS"); $finish; end
endmodule

// ---------------------------------------------------------------- 13
// Two copies of one core. Core 1 sleeps while core 0 keeps working.
// BUG: the copied isolation rule for core 1 still uses u_psm/c0_iso
module w13_twins #(parameter FIX = 0) (input wire clk);
  reg c1_sleep = 0; wire c1_ack; wire [31:0] mv; integer c0_mv = 800, c1_mv; always @* c1_mv = mv;
  wire c1_en, c1_iso, s1, r1, c1_rst_n, c1_sw, g1, c0_req, c1_req, l2_c0_req, l2_c1_req; wire [3:0] st; wire [7:0] h0, k0, h1, k1;
  wire c0_iso = 1'b0;
  psm_core u_psm1 (clk, c1_sleep, c1_ack, c1_en, c1_iso, s1, r1, c1_rst_n, c1_sw, st);
  rail u_sw1 (.clk(clk), .on(c1_sw), .mv(mv), .ack(c1_ack));
  icg u_icg1 (clk, c1_en, g1);
  core_m u_core0 (clk, 1'b1, 1'b1, 1'b0, 1'b0, 1'b1, c0_req, h0, k0);
  core_m u_core1 (g1, c1_rst_n, c1_mv >= 700, s1, r1, 1'b1, c1_req, h1, k1);
  iso_cell u_iso0 (c0_req, c0_iso, l2_c0_req);
  iso_cell u_iso1 (c1_req, FIX ? c1_iso : c0_iso, l2_c1_req);
  integer bad = 0; always @(negedge clk) if (l2_c1_req === 1'bx) bad = bad + 1;
  initial begin #52 c1_sleep = 1; #180 c1_sleep = 0; #148;
    $display("X cycles from core 1 at the L2: %0d -> %s", bad, bad ? "FAIL" : "PASS"); $finish; end
endmodule

// ---------------------------------------------------------------- 14
// The mock problem: core 1 sleeps, wakes, then speeds up. Three separate bugs.
// BUG 1: isolation after the switch. BUG 2: restore without waiting for ack. BUG 3: frequency before voltage
module w14_three #(parameter FIX = 0) (input wire clk);
  reg sleep = 0, boost = 0, fast = 0; wire core_ack; wire [31:0] mv; integer core_mv, vdd_cpu = 800;
  wire clk_en, core_iso, save, restore, core_rst_n, core_sw, gclk, core_req, l2_req; wire [3:0] st; wire [7:0] hist, keep;
  psm_core #(.ISO_LATE(!FIX), .NO_ACK(!FIX)) u_psm (clk, sleep, core_ack, clk_en, core_iso, save, restore, core_rst_n, core_sw, st);
  rail u_sw (.clk(clk), .on(core_sw), .mv(mv), .ack(core_ack));
  always @* core_mv = (mv == 800) ? vdd_cpu : mv;
  icg  u_icg (clk, clk_en, gclk);
  core_m u_core (gclk, core_rst_n, core_mv >= 700, save, restore, 1'b1, core_req, hist, keep);
  iso_cell u_iso (core_req, core_iso, l2_req);
  always @(posedge clk) begin
    if (boost && vdd_cpu < 1000) vdd_cpu <= vdd_cpu + 25;
    fast <= boost && (!FIX || vdd_cpu >= 1000);
  end
  integer b1 = 0, b2 = 0, b3 = 0;
  always @(negedge clk) begin if (l2_req === 1'bx && st < 8 && st > 3) b1 = b1 + 1; if (fast && vdd_cpu < 1000) b3 = b3 + 1; end
  always @(posedge restore) if (core_mv < 700) b2 = b2 + 1;
  initial begin #42 sleep = 1; #160 sleep = 0; #148 boost = 1; #150;
    $display("X at L2: %0d, bad restores: %0d, too fast: %0d -> %s", b1, b2, b3, (b1 + b2 + b3) ? "FAIL" : "PASS"); $finish; end
endmodule
