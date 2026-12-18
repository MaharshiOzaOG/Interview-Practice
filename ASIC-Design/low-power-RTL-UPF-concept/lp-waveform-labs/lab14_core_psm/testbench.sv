// Lab 14 testbench - set BUG to 0, 1 or 2.
// Scenario: the core learns some branches and executes WFI while a snoop is
// still in flight. The PSM asks, the core denies, the PSM backs off and asks
// again once the snoop is answered. The core is powered down; an interrupt
// arrives during the power-down; the PSM finishes, then powers straight back up.
`timescale 1ns/1ps
module tb;
  localparam BUG = 0;
  reg clk = 1'b0, rst_n = 1'b0, wfi = 1'b0, snoop_req = 1'b0, irq = 1'b0;
  reg [7:0] bp_train = 8'h00;
  wire [3:0] psm_st;
  wire fab_bus_valid, fab_snoop_ack, fab_qaccept_n, fab_qdeny, fab_standbywfi;
  core_top #(.BUG(BUG)) dut (.clk(clk), .rst_n(rst_n), .wfi(wfi), .snoop_req(snoop_req),
    .irq(irq), .bp_train(bp_train), .psm_st(psm_st), .fab_bus_valid(fab_bus_valid),
    .fab_snoop_ack(fab_snoop_ack), .fab_qaccept_n(fab_qaccept_n), .fab_qdeny(fab_qdeny),
    .fab_standbywfi(fab_standbywfi));
  always #5 clk = ~clk;

  // ---- checkers, all on the always-on side
  integer errors = 0;
  reg [7:0] bp_before;
  always @(negedge clk)
    if (rst_n && ^{fab_bus_valid, fab_snoop_ack, fab_qaccept_n, fab_qdeny, fab_standbywfi} === 1'bx) begin
      errors = errors + 1;
      $display("%0d ns: ERROR the always-on side sees X from the core (state %0d)", $time, psm_st);
    end
  always @(negedge dut.sw_ack)
    if (snoop_req && !fab_snoop_ack) begin
      errors = errors + 1;
      $display("%0d ns: ERROR power removed while a snoop waits for its answer", $time);
    end

  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
    #12 rst_n = 1'b1;
    repeat (6) @(negedge clk) bp_train = bp_train + 8'h35;   // learn some branches
    // WFI with a snoop in flight: the first request must be denied
    @(negedge clk) begin wfi = 1'b1; snoop_req = 1'b1; end
    @(negedge clk) bp_before = dut.bp_state;                 // frozen during WFI
    fork : snoop_wait
      begin wait (fab_snoop_ack === 1'b1); @(negedge clk) snoop_req = 1'b0; end
      begin
        #300 errors = errors + 1;
        $display("%0d ns: ERROR snoop never answered: the system hangs", $time);
        $display("BUG=%0d  errors = %0d  FAIL", BUG, errors);
        $finish;
      end
    join_any
    disable snoop_wait;
    // the PSM retries and powers the core down; an interrupt arrives mid-way
    wait (psm_st == 4'd4);                                    // SAVE
    @(negedge clk) irq = 1'b1;
    @(negedge clk) irq = 1'b0;
    wait (psm_st == 4'd10);                                   // CLK_ON: just restored
    #1 if (dut.bp_state !== bp_before) begin
      errors = errors + 1;
      $display("%0d ns: ERROR branch-predictor state lost: saved %h, restored %h", $time, bp_before, dut.bp_state);
    end
    @(negedge clk) wfi = 1'b0;                                // the interrupt handler runs
    wait (psm_st == 4'd0);
    repeat (4) @(negedge clk);
    $display("BUG=%0d  errors = %0d  %s", BUG, errors, errors ? "FAIL" : "PASS");
    $finish;
  end
  initial begin #3000 $display("TIMEOUT"); $finish; end
endmodule
