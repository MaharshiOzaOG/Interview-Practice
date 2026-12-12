`timescale 1ns/1ps
// Lab 2 - Clock gate without a test enable (scan shift)
// Lecture link: 4-1 "lp_clock_gating_test_signal must be set before syn_map,
// otherwise check_dft_rules reports CGs that are not controllable in test;
// add_clock_gates_test_connection can still make the connection".
//
// An 8-bit register bank is clock-gated by an ICG. The same flops are also
// a scan chain (scan_en selects scan_in -> r[0] -> ... -> r[7] -> scan_out).
// BUG = 1 : ICG test pin tied to 0   (the tool was never told the test signal)
// BUG = 0 : ICG test pin = scan_en   (what lp_clock_gating_test_signal gives you)

module latch_icg (
  input  wire clk,
  input  wire en,     // functional enable
  input  wire te,     // test enable: forces the clock on in scan mode
  output wire gclk
);
  reg en_latched;
  always @(clk or en or te)
    if (!clk) en_latched = en | te;   // latch open while clk is LOW
  assign gclk = clk & en_latched;
endmodule

module scan_bank #(parameter BUG = 1) (
  input  wire       clk,
  input  wire       rst_n,
  input  wire       func_en,   // functional load enable (from mission logic)
  input  wire       scan_en,   // test mode: shift
  input  wire       scan_in,
  input  wire [7:0] d,
  output wire       gclk,
  output wire       scan_out,
  output reg  [7:0] r
);
  wire te = BUG ? 1'b0 : scan_en;

  latch_icg u_cg (.clk(clk), .en(func_en), .te(te), .gclk(gclk));

  always @(posedge gclk or negedge rst_n)
    if (!rst_n)       r <= 8'h00;
    else if (scan_en) r <= {r[6:0], scan_in};   // shift
    else              r <= d;                   // functional load

  assign scan_out = r[7];
endmodule
