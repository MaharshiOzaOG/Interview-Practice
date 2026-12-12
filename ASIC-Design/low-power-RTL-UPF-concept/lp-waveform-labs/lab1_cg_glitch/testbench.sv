// Lab 1 testbench - EDA Playground: Icarus Verilog 12, tick "Open EPWave after run"
// (or download dump.vcd and open it in your own viewer).
`timescale 1ns/1ps
module tb;
  reg  clk = 1'b0;
  reg  rst_n;          // starts X; the 0 below is a real negedge, so the async reset fires
  reg  en = 1'b0;
  wire gclk_and, gclk_icg;
  wire [3:0] cnt_and, cnt_icg;

  cg_lab dut (.clk(clk), .rst_n(rst_n), .en(en),
              .gclk_and(gclk_and), .gclk_icg(gclk_icg),
              .cnt_and(cnt_and), .cnt_icg(cnt_icg));

  // 100 MHz clock: rises at 5, 15, 25 ... ; HIGH from 5-10, 15-20, ...
  always #5 clk = ~clk;

  // Enable stimulus.
  // 26, 56, 96, 126 : like an enable flop on posedge clk with 1 ns clock-to-Q
  // 76-77           : a 1 ns combinational glitch while clk is HIGH
  // 81-82           : a 1 ns combinational glitch while clk is LOW
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
    rst_n = 1'b0;
    #12 rst_n = 1'b1;
    #14 en = 1'b1;     // t = 26
    #30 en = 1'b0;     // t = 56
    #20 en = 1'b1;     // t = 76  glitch (clk high)
    #1  en = 1'b0;     // t = 77
    #4  en = 1'b1;     // t = 81  glitch (clk low)
    #1  en = 1'b0;     // t = 82
    #14 en = 1'b1;     // t = 96
    #30 en = 1'b0;     // t = 126
    #24;               // t = 150
    $display("Final count: AND gate = %0d   latch ICG = %0d", cnt_and, cnt_icg);
    $finish;
  end

  // Report every rising edge and every narrow pulse on both gated clocks.
  realtime r_and, r_icg;
  always @(posedge gclk_and) begin r_and = $realtime; $display("%6.1f ns  gclk_and rises", $realtime); end
  always @(posedge gclk_icg) begin r_icg = $realtime; $display("%6.1f ns  gclk_icg rises", $realtime); end
  always @(negedge gclk_and) if ($realtime - r_and < 4.99)
    $display("%6.1f ns  gclk_and pulse only %0.1f ns wide (clock high phase is 5 ns)", $realtime, $realtime - r_and);
  always @(negedge gclk_icg) if ($realtime - r_icg < 4.99)
    $display("%6.1f ns  gclk_icg pulse only %0.1f ns wide", $realtime, $realtime - r_icg);
endmodule
