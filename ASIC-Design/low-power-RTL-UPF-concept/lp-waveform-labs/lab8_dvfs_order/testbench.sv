// Lab 8 testbench - BUG = 1: change frequency first going up, voltage first going down.
//                   BUG = 0: voltage up before frequency up; frequency down before voltage down.
`timescale 1ns/1ps
module tb;
  localparam BUG = 1;
  reg  clk = 1'b0, clk_ref = 1'b0, rst_n;
  reg  fast = 1'b0;                    // 0: 16 ns clock, 1: 8 ns clock
  reg  [10:0] target_mv = 11'd800;
  wire [10:0] vdd_mv;
  wire v_ok, err;
  wire [3:0] q_src, d_late, q_dst;

  regulator u_reg (.clk_ref(clk_ref), .target_mv(target_mv), .vdd_mv(vdd_mv), .v_ok(v_ok));
  dvfs_path u_dut (.clk(clk), .rst_n(rst_n), .vdd_mv(vdd_mv), .q_src(q_src), .d_late(d_late), .q_dst(q_dst), .err(err));

  always #5 clk_ref = ~clk_ref;
  always #(fast ? 4.0 : 8.0) clk = ~clk;      // a clock generator that switches between edges

  integer errors = 0;
  always @(posedge clk) #1 if (err) begin
    errors = errors + 1;
    $display("%0d ns: capture error (VDD = %0d mV, period = %0d ns)", $time, vdd_mv, fast ? 8 : 16);
  end

  task go_fast;
    if (BUG) begin fast = 1'b1; target_mv = 11'd1000; wait (v_ok); end
    else     begin target_mv = 11'd1000; wait (v_ok); @(negedge clk) fast = 1'b1; end
  endtask
  task go_slow;
    if (BUG) begin target_mv = 11'd800; wait (v_ok); @(negedge clk) fast = 1'b0; end
    else     begin @(negedge clk) fast = 1'b0; target_mv = 11'd800; wait (v_ok); end
  endtask

  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
    rst_n = 1'b0;
    #20 rst_n = 1'b1;
    #100 $display("%0d ns: request high performance", $time);  go_fast;
    #150 $display("%0d ns: request low power", $time);         go_slow;
    #150 $display("BUG=%0d  capture errors = %0d", BUG, errors);
    $finish;
  end
endmodule
