// Lab 9B testbench - seven enable schemes power up side by side.
// Budget for this domain: peak i_rush <= 300 (the always-on rail next door
// tolerates that much droop) and wake latency <= 24 cycles.
`timescale 1ns/1ps
module tb;
  reg clk = 1'b0, rst_n, wake = 1'b0;
  always #5 clk = ~clk;

  // a: one bit        b: 2 groups, D=2     c: 4 groups, D=1
  // d: 4 groups, D=4  e: 8 groups, D=2     f: 16 groups, D=1   g: 16 groups, D=2
  wire [10:0] va, vb, vc, vd, ve, vf, vg, ia, ib, ic, id, ie, if_, ig;
  wire        ga, gb, gc, gd, ge, gf, gg;
  wire [7:0]  la, lb, lc, ld, le, lf, lg;
  wire [4:0]  ra, rb, rc, rd, re, rf, rg;
  domain #(.G(1),  .D(1)) a (clk, rst_n, wake, va, ia,  ga, la, ra);
  domain #(.G(2),  .D(2)) b (clk, rst_n, wake, vb, ib,  gb, lb, rb);
  domain #(.G(4),  .D(1)) c (clk, rst_n, wake, vc, ic,  gc, lc, rc);
  domain #(.G(4),  .D(4)) d (clk, rst_n, wake, vd, id,  gd, ld, rd);
  domain #(.G(8),  .D(2)) e (clk, rst_n, wake, ve, ie,  ge, le, re);
  domain #(.G(16), .D(1)) f (clk, rst_n, wake, vf, if_, gf, lf, rf);
  domain #(.G(16), .D(2)) g (clk, rst_n, wake, vg, ig,  gg, lg, rg);

  integer pa = 0, pb = 0, pc = 0, pd = 0, pe = 0, pf = 0, pg = 0;
  always @(negedge clk) begin
    if (ia  > pa) pa = ia;   if (ib > pb) pb = ib;   if (ic > pc) pc = ic;
    if (id  > pd) pd = id;   if (ie > pe) pe = ie;   if (if_ > pf) pf = if_;
    if (ig  > pg) pg = ig;
  end

  task row(input [8*12-1:0] name, input integer g, input integer d, input integer peak, input integer lat);
    $display("%s  G=%2d D=%0d  nets=%2d  peak i_rush=%4d %s  latency=%3d %s", name, g, d, g, peak,
             (peak <= 300) ? "ok  " : "OVER", lat, (lat <= 24) ? "ok" : "OVER");
  endtask

  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
    rst_n = 1'b0;
    #12 rst_n = 1'b1;
    #20 @(negedge clk) wake = 1'b1;  @(negedge clk) wake = 1'b0;
    #400;
    row("a one bit  ",  1, 1, pa, la);
    row("b 2 groups ",  2, 2, pb, lb);
    row("c 4 groups ",  4, 1, pc, lc);
    row("d 4 groups ",  4, 4, pd, ld);
    row("e 8 groups ",  8, 2, pe, le);
    row("f 16 groups", 16, 1, pf, lf);
    row("g 16 groups", 16, 2, pg, lg);
    $finish;
  end
endmodule
