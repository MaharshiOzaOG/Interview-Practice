// Lab 10 testbench - set BUG to 1 (supplies swapped in the cluster UPF) or 0 (correct).
`timescale 1ns/1ps
module tb;
  localparam BUG = 1;
  reg clk = 1'b0, rst_n, sleep1 = 1'b0, wake1 = 1'b0;
  wire iso0, iso1, sw0, sw1, ack0, ack1, vdd_core0, vdd_core1;
  wire [7:0] d0_raw, d1_raw, d0_iso, d1_iso;
  wire [11:0] l2_acc;

  cluster #(.BUG(BUG)) dut (.clk(clk), .rst_n(rst_n), .sleep1(sleep1), .wake1(wake1),
    .iso0(iso0), .iso1(iso1), .sw0(sw0), .sw1(sw1), .ack0(ack0), .ack1(ack1),
    .vdd_core0(vdd_core0), .vdd_core1(vdd_core1),
    .d0_raw(d0_raw), .d1_raw(d1_raw), .d0_iso(d0_iso), .d1_iso(d1_iso), .l2_acc(l2_acc));

  always #5 clk = ~clk;

  // The per-instance rule a hierarchical testbench should bind to every core:
  // "while a core's supply is off, that core's isolation must be on".
  integer viol0 = 0, viol1 = 0, xcyc = 0;
  always @(posedge clk) if (rst_n === 1'b1) begin
    if (!vdd_core0 && !iso0) begin viol0 = viol0 + 1; if (viol0 == 1) $display("%0d ns: u_core0 is unpowered but iso0 = 0", $time); end
    if (!vdd_core1 && !iso1) begin viol1 = viol1 + 1; if (viol1 == 1) $display("%0d ns: u_core1 is unpowered but iso1 = 0", $time); end
    if (^l2_acc === 1'bx) xcyc = xcyc + 1;
  end

  reg [7:0] d0_before;
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
    rst_n = 1'b0;
    #12 rst_n = 1'b1;
    #50 d0_before = d0_raw;
    @(negedge clk) sleep1 = 1'b1;  @(negedge clk) sleep1 = 1'b0;
    #60  @(negedge clk) wake1 = 1'b1;  @(negedge clk) wake1 = 1'b0;
    #80;
    $display("BUG=%0d  core0 before sleep = %h, core0 now = %h", BUG, d0_before, d0_raw);
    $display("BUG=%0d  rule violations: core0 %0d, core1 %0d   cycles with X in L2 = %0d   l2_acc = %h",
             BUG, viol0, viol1, xcyc, l2_acc);
    $finish;
  end
endmodule
