`timescale 1ns/1ps
// Lab 4 - Activity-Driven Restructuring (ADR)
// Lecture link: 4-3, slide "Activity-Driven Restructuring": the same 4-input
// AND cone, input toggle rates 0.100 / 0.050 / 0.050 / 0.025 per ns.
// Before ADR the busiest net enters the FIRST gate; after ADR it enters the
// LAST gate ("push high-activity nets further down the cone"). 83 nW -> 66 nW.
// Same function, different internal switching. Count the toggles.

module and_cone_before (input wire a, b, c, d, output wire n1, n2, y);
  assign n1 = a  & b;     // a = busiest input, at the start of the chain
  assign n2 = n1 & c;
  assign y  = n2 & d;
endmodule

module and_cone_after (input wire a, b, c, d, output wire m1, m2, z);
  assign m1 = d  & b;     // quietest input first
  assign m2 = m1 & c;
  assign z  = m2 & a;     // busiest input last
endmodule

module adr_lab (
  input  wire a, b, c, d,
  output wire n1, n2, y,     // before ADR
  output wire m1, m2, z      // after ADR
);
  and_cone_before u_before (.a(a), .b(b), .c(c), .d(d), .n1(n1), .n2(n2), .y(y));
  and_cone_after  u_after  (.a(a), .b(b), .c(c), .d(d), .m1(m1), .m2(m2), .z(z));
endmodule
