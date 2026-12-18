// Lab 15 testbench - set VARIANT (0 mobile UPF, 1 server UPF) and BUG (0 or 1).
// Scenario: both cores go to sleep; another cluster snoops this L2; core 0 wakes.
`timescale 1ns/1ps
module tb;
  localparam VARIANT = 1;
  localparam BUG = 0;
  reg clk = 1'b0, rst_n = 1'b0, c0_sleep = 1'b0, c1_sleep = 1'b0, ext_snoop = 1'b0;
  wire fab_snoop_resp, illegal, c0_on, c1_on, l2_on;
  wire [2:0] psm_st;
  cluster_top #(.VARIANT(VARIANT), .BUG(BUG)) dut (.clk(clk), .rst_n(rst_n),
    .c0_sleep(c0_sleep), .c1_sleep(c1_sleep), .ext_snoop(ext_snoop),
    .fab_snoop_resp(fab_snoop_resp), .illegal(illegal), .c0_on(c0_on), .c1_on(c1_on),
    .l2_on(l2_on), .psm_st(psm_st));
  always #5 clk = ~clk;

  integer errors = 0, x_seen = 0, illegal_seen = 0, snoop_answered = 0;
  always @(negedge clk) if (rst_n) begin
    if (fab_snoop_resp === 1'bx) x_seen = x_seen + 1;
    if (illegal) illegal_seen = illegal_seen + 1;
    if (fab_snoop_resp === 1'b1) snoop_answered = 1;
  end

  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
    #12 rst_n = 1'b1;
    repeat (3) @(negedge clk);
    c1_sleep = 1'b1;
    repeat (3) @(negedge clk);
    c0_sleep = 1'b1;
    repeat (16) @(negedge clk);
    ext_snoop = 1'b1;                       // another cluster snoops this L2
    repeat (2) @(negedge clk);
    ext_snoop = 1'b0;
    repeat (4) @(negedge clk);
    c0_sleep = 1'b0;                        // core 0 wakes
    repeat (12) @(negedge clk);
    $display("VARIANT=%0s BUG=%0d", VARIANT ? "server" : "mobile", BUG);
    $display("  cycles in a state the PST does not list : %0d", illegal_seen);
    $display("  cycles the fabric saw X from the L2     : %0d", x_seen);
    $display("  snoop from the other cluster answered   : %0s", snoop_answered ? "yes" :
             (VARIANT ? "NO" : "no (L2 off and flushed: the snoop filter knows it holds nothing)"));
    errors = illegal_seen + x_seen + ((VARIANT == 1 && !snoop_answered) ? 1 : 0);
    $display("  %s", errors ? "FAIL" : "PASS");
    $finish;
  end
endmodule
