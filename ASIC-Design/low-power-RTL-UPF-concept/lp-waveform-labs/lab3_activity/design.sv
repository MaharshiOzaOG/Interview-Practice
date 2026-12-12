`timescale 1ns/1ps
// Lab 3 - Switching activity: toggle rate and static probability
// Lecture link: 3-1 (alpha*C*V^2*f; 2-input AND with independent inputs at
// probability 1/2 -> transition factor 3/8; only 00/11 patterns -> 0.5),
// 4-2 (TCF/SAIF hold toggle count + probability; clocks get activity from the
// clock definition; primary-input default = probability 0.5, 0.02 toggles/ns;
// sequential outputs are the start points for propagation).

module latch_icg (input wire clk, input wire en, input wire te, output wire gclk);
  reg en_latched;
  always @(clk or en or te) if (!clk) en_latched = en | te;
  assign gclk = clk & en_latched;
endmodule

module activity_lab (
  input  wire       clk,
  input  wire       rst_n,
  input  wire       a_in, b_in, c_in,   // random primary inputs from the testbench
  output reg  [3:0] cnt,                // free-running counter
  output reg        a, b, c, c2,        // registered inputs (sequential outputs)
  output wire       y_ind,              // a & b : independent inputs
  output wire       y_corr,             // c & c2: inputs always equal (00 or 11)
  output wire       en8,                // enable: 1 cycle in 8
  output wire       gclk                // clock of an enabled register bank
);
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin cnt <= 4'd0; a <= 1'b0; b <= 1'b0; c <= 1'b0; c2 <= 1'b0; end
    else begin
      cnt <= cnt + 4'd1;
      a <= a_in;  b <= b_in;
      c <= c_in;  c2 <= c_in;           // same source -> fully correlated
    end

  assign y_ind  = a & b;
  assign y_corr = c & c2;
  assign en8    = (cnt[2:0] == 3'd7);

  latch_icg u_cg (.clk(clk), .en(en8), .te(1'b0), .gclk(gclk));
endmodule
