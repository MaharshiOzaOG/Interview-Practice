`timescale 1ns/1ns
`include "snip_iso.v"
`include "snip_sw.v"
`include "snip_ls.v"
`include "snip_icg.v"
module tb_cells;
  // 1) isolation truth table
  reg d, iso_en; wire q0, q1, ql;
  iso_clamp0 a (.d(d), .iso_en(iso_en), .q(q0));
  iso_clamp1 b (.d(d), .iso_en(iso_en), .q(q1));
  iso_latch  c (.d(d), .iso_en(iso_en), .q(ql));
  // 2) switch chain ripple
  reg up = 0; wire ok; wire [3:0] wk, st;
  sw_weak_strong sws (.up(up), .ok(ok), .weak_on(wk), .strong_on(st));
  // 3) clock gate vs plain AND
  reg clk = 0, en = 0; wire gclk;
  icg cg (.clk(clk), .en(en), .gclk(gclk));
  wire bad = clk & en;
  // 4) level shifter
  reg lin = 1, vl = 1, vh = 1; wire lout;
  ls_up ls (.in(lin), .vddl_on(vl), .vddh_on(vh), .out(lout));
  initial begin
    $display("--- isolation: d iso_en | clamp0 clamp1 latch");
    d=1; iso_en=0; #1 $display("    %b  %b      |   %b      %b      %b", d, iso_en, q0, q1, ql);
    d=0;           #1 $display("    %b  %b      |   %b      %b      %b", d, iso_en, q0, q1, ql);
    d=1;           #1 $display("    %b  %b      |   %b      %b      %b", d, iso_en, q0, q1, ql);
    iso_en=1;      #1 $display("    %b  %b      |   %b      %b      %b", d, iso_en, q0, q1, ql);
    d=1'bx;        #1 $display("    %b  %b      |   %b      %b      %b   <- source domain off", d, iso_en, q0, q1, ql);
    iso_en=0;      #1 $display("    %b  %b      |   %b      %b      %b   <- isolation released too early", d, iso_en, q0, q1, ql);
    #44 $display("--- switch chains: up rises at t=50 (time ns | weak strong ok)");
    up = 1;
    #20;
    $display("--- level shifter: in=%b with both supplies -> out=%b", lin, lout);
    vl = 0; #1 $display("    in=%b with VDDL off -> out=%b", lin, lout);
    $display("--- clock gate: en goes 1 in the MIDDLE of a high clock phase");
    #(100-$time) clk = 1; #2 en = 1; #3 clk = 0; #5 clk = 1; #5 clk = 0; #2;
    $finish;
  end
  integer t1 = -1, t2 = -1;   // print once per time step, after it settles
  always @(wk or st or ok) if ($time >= 50 && $time != t1) begin t1 = $time; $strobe("    t=%0d | %b  %b  %b", $time, wk, st, ok); end
  always @(clk or bad or gclk) if ($time >= 100 && $time != t2) begin t2 = $time; $strobe("    t=%0d  clk=%b  en=%b | plain clk&en=%b  icg gclk=%b", $time, clk, en, bad, gclk); end
endmodule
