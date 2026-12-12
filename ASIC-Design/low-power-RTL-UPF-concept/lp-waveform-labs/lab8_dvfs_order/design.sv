`timescale 1ns/1ps
// Lab 8 - DVFS: change voltage and frequency in the right order
// Lecture link: 5, "What is DVFS": "when scaling the voltage, we must scale the
// frequency in the same proportion to meet signal propagation delay
// requirements"; "DVFS requires multi-mode multi-corner analysis" (the Slow
// mode runs Dull at 0.9 V / 66 MHz, Baseline at 1.08 V / 125 MHz).
//
// A launch flop, a logic path whose delay depends on VDD, and a capture flop.
//   VDD = 1.0 V -> path delay  6 ns   (fast clock, period  8 ns, is safe)
//   VDD = 0.8 V -> path delay 11 ns   (needs the slow clock, period 16 ns)
// The regulator ramps 25 mV every 10 ns, so a change takes 80 ns.

module regulator (
  input  wire        clk_ref,          // free-running 100 MHz reference
  input  wire [10:0] target_mv,
  output reg  [10:0] vdd_mv,
  output wire        v_ok
);
  initial vdd_mv = 11'd800;
  always @(posedge clk_ref)
    if      (vdd_mv < target_mv) vdd_mv <= vdd_mv + 11'd25;
    else if (vdd_mv > target_mv) vdd_mv <= vdd_mv - 11'd25;
  assign v_ok = (vdd_mv == target_mv);
endmodule

module dvfs_path (
  input  wire        clk, rst_n,
  input  wire [10:0] vdd_mv,
  output reg  [3:0]  q_src,            // launch flop
  output reg  [3:0]  d_late,           // the same data after the path delay
  output reg  [3:0]  q_dst,            // capture flop
  output reg         err               // capture flop got the wrong value
);
  real dly;
  always @* dly = 6.0 + (1000 - vdd_mv) * 0.025;   // ns

  always @(q_src) d_late <= #(dly) q_src;           // transport delay through the path

  reg [3:0] q_exp;
  reg       armed;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin q_src <= 4'd0; q_dst <= 4'd0; q_exp <= 4'd0; armed <= 1'b0; end
    else begin
      q_src <= q_src + 4'd1;           // new data every cycle
      q_dst <= d_late;                 // what actually arrived
      q_exp <= q_src;                  // what should have arrived
      armed <= 1'b1;
    end
  always @* err = armed && (q_dst !== q_exp);
endmodule
