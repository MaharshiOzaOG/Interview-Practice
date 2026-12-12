// Lab 7 testbench - FIX = 0 shows the slide's netlist, FIX = 1 the corrected one.
`timescale 1ns/1ps
module tb;
  localparam FIX = 0;
  reg clk = 1'b0, rst_n, iso = 1'b0, vdd_on = 1'b1;
  wire [3:0] c, c_iso;
  iso_lab #(.FIX(FIX)) dut (.clk(clk), .rst_n(rst_n), .iso(iso), .vdd_on(vdd_on), .c(c), .c_iso(c_iso));
  always #5 clk = ~clk;

  // Checker: while isolated every crossing must read 0; while running it must follow Dom1.
  integer k, err [0:3];
  initial for (k = 0; k < 4; k = k + 1) err[k] = 0;
  always @(negedge clk) if (rst_n === 1'b1)
    for (k = 0; k < 4; k = k + 1)
      if (iso ? (c_iso[k] !== 1'b0) : (c_iso[k] !== c[k])) err[k] = err[k] + 1;

  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
    rst_n = 1'b0;
    #12 rst_n = 1'b1;
    #50 iso = 1'b1;        // isolate
    #20 vdd_on = 1'b0;     // Dom1 off
    #60 vdd_on = 1'b1;     // Dom1 back on ...
    rst_n = 1'b0; #10 rst_n = 1'b1;   // ... and reset (no retention here)
    #10 iso = 1'b0;        // release
    #50;
    for (k = 0; k < 4; k = k + 1)
      $display("c%0d: %0d bad cycles %s", k + 1, err[k], err[k] ? "<-- wrong" : "ok");
    $finish;
  end
endmodule
