`timescale 1ns/1ns
`include "snip_iso.v"
`include "snip_sw.v"
`include "snip_ret.v"
`include "snip_icg.v"
`include "snip_top.v"
module tb_mini;
  reg clk = 0, clk_en = 1, iso_en = 0, save = 0, restore = 0, pso = 0;
  wire [3:0] seen, raw; wire ack;
  mini_chip dut (.clk(clk), .clk_en(clk_en), .iso_en(iso_en), .save(save), .restore(restore),
                 .pso(pso), .seen_by_aon(seen), .raw_from_pd1(raw), .ack(ack));
  always #5 clk = ~clk;
  task show(input [8*14-1:0] what);
    $display("%s | cnt=%h  raw_from_pd1=%h  seen_by_aon=%h  ack=%b", what, dut.cnt, raw, seen, ack);
  endtask
  initial begin
`include "snip_seq.v"
    $finish;
  end
endmodule
