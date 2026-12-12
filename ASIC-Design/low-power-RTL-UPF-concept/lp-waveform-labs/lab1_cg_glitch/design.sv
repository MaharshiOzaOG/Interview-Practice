`timescale 1ns/1ps
// Lab 1 - Clock gating: plain AND gate vs latch-based ICG
// Lecture link: 4-1 (clock-gating logic = CGIC, user module, or discrete
// logic; CGIC type "latch negedge precontrol"), 3-1 (clock gating).
//
// Both gated clocks drive the same 4-bit counter. Only the enable logic
// differs. Find, in the waveform, every place where the two counters
// stop agreeing and explain it.

// Gate 1: AND gate only. No latch.
module and_clock_gate (
  input  wire clk,
  input  wire en,
  output wire gclk
);
  assign gclk = clk & en;
endmodule

// Gate 2: what an integrated clock-gating cell (CGIC) does inside.
// The latch is open while clk is LOW and closed while clk is HIGH,
// so en can only change the gated clock between pulses.
module latch_icg (
  input  wire clk,
  input  wire en,     // functional enable
  input  wire te,     // test enable (used in Lab 2)
  output wire gclk
);
  reg en_latched;
  always @(clk or en or te)
    if (!clk) en_latched = en | te;
  assign gclk = clk & en_latched;
endmodule

module cg_lab (
  input  wire       clk,
  input  wire       rst_n,
  input  wire       en,
  output wire       gclk_and,
  output wire       gclk_icg,
  output reg  [3:0] cnt_and,
  output reg  [3:0] cnt_icg
);
  and_clock_gate u_and (.clk(clk), .en(en), .gclk(gclk_and));
  latch_icg      u_icg (.clk(clk), .en(en), .te(1'b0), .gclk(gclk_icg));

  always @(posedge gclk_and or negedge rst_n)
    if (!rst_n) cnt_and <= 4'd0;
    else        cnt_and <= cnt_and + 4'd1;

  always @(posedge gclk_icg or negedge rst_n)
    if (!rst_n) cnt_icg <= 4'd0;
    else        cnt_icg <= cnt_icg + 4'd1;
endmodule
