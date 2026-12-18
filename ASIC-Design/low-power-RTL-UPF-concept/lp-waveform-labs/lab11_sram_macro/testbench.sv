// Lab 11 testbench - set MODE to 0 (correct), 1 (switch off before DS), 2 (access inside tWAKE).
`timescale 1ns/1ps
module tb;
  localparam MODE = 1;
  reg clk = 1'b0, rst_n, sleep_req = 1'b0, wake_req = 1'b0, ce = 1'b0, we = 1'b0;
  reg  [3:0] a = 4'd0;
  reg  [7:0] d = 8'd0;
  wire [7:0] q;
  wire ds, sw_en, vddp, ready;
  wire [2:0] state;

  sram_lab #(.MODE(MODE)) dut (.clk(clk), .rst_n(rst_n), .sleep_req(sleep_req), .wake_req(wake_req),
    .ce(ce), .we(we), .a(a), .d(d), .q(q), .ds(ds), .sw_en(sw_en), .vddp(vddp), .ready(ready), .state(state));

  always #5 clk = ~clk;

  integer k, errors = 0;
  reg [7:0] exp;
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
    rst_n = 1'b0;
    #12 rst_n = 1'b1;
    // write A0, B1, C2, D3 to addresses 0..3
    for (k = 0; k < 4; k = k + 1) begin
      @(negedge clk) ce = 1'b1; we = 1'b1; a = k; d = 8'hA0 + 8'h11 * k;
    end
    @(negedge clk) ce = 1'b0; we = 1'b0;
    @(negedge clk) sleep_req = 1'b1; @(negedge clk) sleep_req = 1'b0;
    #50 @(negedge clk) wake_req = 1'b1; @(negedge clk) wake_req = 1'b0;
    wait (ready === 1'b1);
    // read back addresses 0..3 as soon as the PMU says ready
    for (k = 0; k < 4; k = k + 1) begin
      @(negedge clk) ce = 1'b1; we = 1'b0; a = k;
      exp = 8'hA0 + 8'h11 * k;
      @(posedge clk) #1;
      if (q !== exp) begin
        errors = errors + 1;
        $display("%0d ns: read addr %0d = %h, expected %h", $time, k, q, exp);
      end
    end
    @(negedge clk) ce = 1'b0;
    #20;
    $display("MODE=%0d  read-back errors = %0d of 4", MODE, errors);
    $finish;
  end
endmodule
