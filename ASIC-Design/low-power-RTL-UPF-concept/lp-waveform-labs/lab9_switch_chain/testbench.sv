// Lab 9 testbench - set MODE to 0, 1 or 2.
`timescale 1ns/1ps
module tb;
  localparam MODE = 0;
  reg clk = 1'b0, rst_n, wake = 1'b0;
  wire pr, pe, ack1, ack2, pwr_good, timeout;
  wire [7:0] ro, eo;
  wire [3:0] turning_on, mains_on;

  sw_lab #(.MODE(MODE)) dut (.clk(clk), .rst_n(rst_n), .wake(wake), .pr(pr), .pe(pe),
    .ack1(ack1), .ack2(ack2), .pwr_good(pwr_good), .timeout(timeout), .ro(ro), .eo(eo),
    .turning_on(turning_on), .mains_on(mains_on));

  always #5 clk = ~clk;

  integer peak = 0, early_mains = 0;
  reg ack2_early = 1'b0;
  always @(negedge clk) begin
    if (ack2 && !pe) ack2_early = 1'b1;
    if (turning_on > peak) peak = turning_on;
    if (!pe && mains_on > early_mains) early_mains = mains_on;
  end

  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
    rst_n = 1'b0;
    #12 rst_n = 1'b1;
    #20 @(negedge clk) wake = 1'b1;  @(negedge clk) wake = 1'b0;
    #400;
    $display("MODE=%0d  peak stages switching on in one cycle = %0d", MODE, peak);
    $display("         main stages already on before PE = %0d", early_mains);
    $display("         ack2 seen before PE: %0d   power-good: %0d   timeout: %0d",
             ack2_early, pwr_good, timeout);
    $finish;
  end
  always @(posedge ack2) $display("%0d ns: ack2 rises (pe = %0d)", $time, pe);
  always @(posedge ack1) $display("%0d ns: ack1 rises", $time);
endmodule
