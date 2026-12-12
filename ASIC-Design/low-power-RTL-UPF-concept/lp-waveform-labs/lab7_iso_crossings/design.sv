`timescale 1ns/1ps
// Lab 7 - Four crossings, one isolation rule (the lecture's Conformal Verify example)
// Lecture link: 7, "Example: Isolation Check":
//   create_isolation_rule -from Dom1 -to Dom2 -isolation_condition xc/Iso -isolation_output low
//   CLP reports: c1 isolation type is high, not low; c2 isolation control polarity
//   is wrong; c4 has no isolation.   (UPF: set_isolation ... -clamp_value 0
//   -isolation_signal xc/Iso -isolation_sense high)
// FIX = 0 : the netlist as drawn on the slide (three of four crossings wrong)
// FIX = 1 : all four crossings use a proper clamp-0 cell, enable active high

module dom1 (input wire clk, rst_n, vdd_on, output wire [3:0] c);   // switchable
  reg [3:0] cnt;
  always @(posedge clk or negedge vdd_on or negedge rst_n)
    if (!vdd_on)     cnt <= 4'bxxxx;
    else if (!rst_n) cnt <= 4'd0;
    else             cnt <= cnt + 4'd1;
  assign c = vdd_on ? cnt : 4'bxxxx;
endmodule

module iso_crossings #(parameter FIX = 0) (
  input  wire       iso,          // xc/Iso, from the always-on controller, active high
  input  wire [3:0] c,            // raw outputs of Dom1
  output wire [3:0] c_iso         // what Dom2 receives
);
  generate if (FIX) begin : good
    assign c_iso = c & {4{~iso}};          // AND-type, clamp 0, enable active high
  end else begin : as_drawn
    assign c_iso[0] = c[0] | iso;          // c1: OR-type cell -> clamps HIGH
    assign c_iso[1] = c[1] & iso;          // c2: AND cell, enable polarity inverted
    assign c_iso[2] = c[2] & ~iso;         // c3: correct
    assign c_iso[3] = c[3];                // c4: no isolation cell at all
  end endgenerate
endmodule

module iso_lab #(parameter FIX = 0) (
  input  wire       clk, rst_n, iso, vdd_on,
  output wire [3:0] c, c_iso
);
  dom1 u_dom1 (.clk(clk), .rst_n(rst_n), .vdd_on(vdd_on), .c(c));
  iso_crossings #(.FIX(FIX)) u_iso (.iso(iso), .c(c), .c_iso(c_iso));
endmodule
