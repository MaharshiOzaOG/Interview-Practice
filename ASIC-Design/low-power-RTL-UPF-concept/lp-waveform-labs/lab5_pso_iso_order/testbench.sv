// Lab 5 testbench - set BUG to 1 (broken) or 0 (fixed).
`timescale 1ns/1ps
module tb;
  localparam BUG = 1;
  reg clk = 1'b0, rst_n, sleep_req = 1'b0, wake_req = 1'b0;
  wire iso_en, sw_en, pwr_ack, pd_rst_n;
  wire [2:0] state;
  wire [7:0] data_raw, data_iso;
  wire [11:0] acc;

  pso_lab #(.BUG(BUG)) dut (.clk(clk), .rst_n(rst_n), .sleep_req(sleep_req), .wake_req(wake_req),
    .iso_en(iso_en), .sw_en(sw_en), .pwr_ack(pwr_ack), .pd_rst_n(pd_rst_n), .state(state),
    .data_raw(data_raw), .data_iso(data_iso), .acc(acc));

  always #5 clk = ~clk;

  integer x_cycles = 0;
  always @(posedge clk) if (rst_n === 1'b1 && ^data_iso === 1'bx) begin
    x_cycles = x_cycles + 1;
    $display("%0d ns: X crosses into the always-on domain (data_iso = %h)", $time, data_iso);
  end

  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
    rst_n = 1'b0;
    #12 rst_n = 1'b1;
    #60  @(negedge clk) sleep_req = 1'b1;  @(negedge clk) sleep_req = 1'b0;
    #80  @(negedge clk) wake_req  = 1'b1;  @(negedge clk) wake_req  = 1'b0;
    #100;
    $display("BUG=%0d  cycles with X on data_iso = %0d   final acc = %h", BUG, x_cycles, acc);
    $finish;
  end
endmodule
