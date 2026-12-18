// Lab 13 testbench.
//   BUG = 1 : voltage drops while the clock still runs; clock restarts before the voltage is back
//   BUG = 0 : clock stopped before the drop, restarted after v_ok
//   SIM = 0 : RET modelled as CORRUPT_STATE_ON_CHANGE
//   SIM = 1 : RET modelled as CORRUPT_ON_ACTIVITY
//   SIM = 2 : RET modelled as NORMAL (optimistic UPF)
`timescale 1ns/1ps
module tb;
  localparam BUG = 1;
  localparam SIM = 0;
  reg clk = 1'b0, rst_n, drowsy_req = 1'b0, wake_req = 1'b0, cfg_we = 1'b0;
  reg  [7:0] cfg_d = 8'h00;
  wire gclk, clk_en, want_ret, v_ok;
  wire [1:0] vstate, state;
  wire [7:0] cnt, cfg;

  simstate_lab #(.BUG(BUG), .SIM(SIM)) dut (.clk(clk), .rst_n(rst_n), .drowsy_req(drowsy_req),
    .wake_req(wake_req), .cfg_we(cfg_we), .cfg_d(cfg_d), .gclk(gclk), .clk_en(clk_en),
    .want_ret(want_ret), .v_ok(v_ok), .vstate(vstate), .state(state), .cnt(cnt), .cfg(cfg));

  always #5 clk = ~clk;

  integer gclk_at_ret = 0;
  always @(posedge gclk) if (vstate == 2'd1) begin
    gclk_at_ret = gclk_at_ret + 1;
    if (gclk_at_ret == 1) $display("%0d ns: clock edge in PD_CPU while the supply is at RET", $time);
  end

  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
    rst_n = 1'b0;
    #12 rst_n = 1'b1;
    @(negedge clk) cfg_we = 1'b1; cfg_d = 8'h5A; @(negedge clk) cfg_we = 1'b0;
    #40;
    @(negedge clk) drowsy_req = 1'b1; @(negedge clk) drowsy_req = 1'b0;
    #70 @(negedge clk) wake_req = 1'b1; @(negedge clk) wake_req = 1'b0;
    #60;
    $display("BUG=%0d SIM=%0d  clock edges at RET = %0d   cnt now = %h   cfg now = %h (written 5a)",
             BUG, SIM, gclk_at_ret, cnt, cfg);
    $finish;
  end
endmodule
