// Lab 6 testbench - set MODE to 0, 1 or 2.
`timescale 1ns/1ps
module tb;
  localparam MODE = 1;
  reg clk = 1'b0, rst_n, sleep_req = 1'b0, wake_req = 1'b0;
  wire iso_en, save, restore, sw_en, pwr_ack;
  wire [2:0] state;
  wire [7:0] q_out, shadow, data_iso;

  ret_lab #(.MODE(MODE)) dut (.clk(clk), .rst_n(rst_n), .sleep_req(sleep_req), .wake_req(wake_req),
    .iso_en(iso_en), .save(save), .restore(restore), .sw_en(sw_en), .pwr_ack(pwr_ack), .state(state),
    .q_out(q_out), .shadow(shadow), .data_iso(data_iso));

  always #5 clk = ~clk;

  reg [7:0] before_sleep;
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
    rst_n = 1'b0;
    #12 rst_n = 1'b1;
    #80 @(negedge clk) sleep_req = 1'b1;
    before_sleep = q_out;
    @(negedge clk) sleep_req = 1'b0;
    #60 @(negedge clk) wake_req = 1'b1;  @(negedge clk) wake_req = 1'b0;
    @(negedge iso_en) #1;                // isolation released: the domain is back
    // Correct behaviour: the restore edge loads the shadow value, and the release
    // edge counts once more, so the counter must now read shadow + 1.
    $display("MODE=%0d  counter at sleep request = %h, value saved in shadow = %h, counter at release = %h",
             MODE, before_sleep, shadow, q_out);
    if (q_out === shadow + 8'd1) $display("PASS: state came back and the counter runs on");
    else                         $display("FAIL: expected %h at release", shadow + 8'd1);
    #40 $display("40 ns later the counter = %h", q_out);
    $finish;
  end
endmodule
