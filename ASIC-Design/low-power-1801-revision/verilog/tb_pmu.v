`timescale 1ns/1ns
`include "snip_iso.v"
`include "snip_sw.v"
`include "snip_ret.v"
`include "snip_icg.v"
`include "snip_top.v"
`include "snip_pmu.v"
module tb_pmu;
  reg clk = 0, rst_n = 0, sleep_req = 0;
  wire clk_en, iso_en, save, restore, pso, ack; wire [2:0] st; wire [3:0] seen, raw;
  pmu       p (.clk(clk), .rst_n(rst_n), .sleep_req(sleep_req), .sw_ack(ack), .clk_en(clk_en),
               .iso_en(iso_en), .save(save), .restore(restore), .pso(pso), .st(st));
  mini_chip c (.clk(clk), .clk_en(clk_en), .iso_en(iso_en), .save(save), .restore(restore),
               .pso(pso), .seen_by_aon(seen), .raw_from_pd1(raw), .ack(ack));
  always #5 clk = ~clk;
  reg [8*7-1:0] name;
  always @* case (st) 0: name = "RUN"; 1: name = "CLK_OFF"; 2: name = "ISO_ON"; 3: name = "SAVE";
                      4: name = "OFF"; 5: name = "WAKE"; 6: name = "RESTORE"; default: name = "ISO_OFF"; endcase
  always @(negedge clk) if (rst_n)
    $display("%7s clk_en=%b iso_en=%b save=%b pso=%b ack=%b restore=%b | cnt=%h seen_by_aon=%h",
             name, clk_en, iso_en, save, pso, ack, restore, c.cnt, seen);
  initial begin
    c.r.q = 0; #12 rst_n = 1;
    repeat (3) @(posedge clk);
    sleep_req = 1; repeat (6) @(posedge clk);
    sleep_req = 0; wait (st == 0); repeat (3) @(posedge clk); #1 $finish;
  end
endmodule
