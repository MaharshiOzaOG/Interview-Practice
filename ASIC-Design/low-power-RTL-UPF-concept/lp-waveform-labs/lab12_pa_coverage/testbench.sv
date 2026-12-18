// Lab 12 testbench.
//   TEST = 0 : directed test: sleep, wait, wake, twice.
//   TEST = 1 : the directed test plus two corner cases (wake during power-down,
//              reset while off), added because the coverage report showed holes.
//   BUG  = 1 : the obvious PMU; BUG = 0 : the fixed PMU.
// Icarus has no covergroups, so the bins are counted by hand below; §17.3 shows
// the same model as a SystemVerilog covergroup.
`timescale 1ns/1ps
module tb;
  localparam TEST = 0;
  localparam BUG  = 1;
  reg clk = 1'b0, rst_n, sleep_req = 1'b0, wake_req = 1'b0;
  wire iso_en, sw_en, pwr_ack, pd_rst_n;
  wire [2:0] state;
  wire [7:0] data_iso;

  cov_lab #(.BUG(BUG)) dut (.clk(clk), .rst_n(rst_n), .sleep_req(sleep_req), .wake_req(wake_req),
    .iso_en(iso_en), .sw_en(sw_en), .pwr_ack(pwr_ack), .pd_rst_n(pd_rst_n), .state(state), .data_iso(data_iso));

  always #5 clk = ~clk;

  // ---------------- coverage model ----------------
  // bins: 7 states, 9 legal transitions (7 normal + 2 aborts), 2 scenarios
  reg [6:0] st_hit = 0;
  reg [8:0] tr_hit = 0;           // RUN>ISO ISO>OFF OFF>SLEEP SLEEP>ON ON>RST RST>REL REL>RUN ISO>REL OFF>ON
  reg       sc_wake_in_down = 0, sc_reset_while_off = 0;
  reg [2:0] prev = 3'd0;
  always @(posedge clk) if (rst_n === 1'b1) begin
    st_hit[state] <= 1'b1;
    case ({prev, state})
      {3'd0,3'd1}: tr_hit[0] <= 1'b1;  {3'd1,3'd2}: tr_hit[1] <= 1'b1;
      {3'd2,3'd3}: tr_hit[2] <= 1'b1;  {3'd3,3'd4}: tr_hit[3] <= 1'b1;
      {3'd4,3'd5}: tr_hit[4] <= 1'b1;  {3'd5,3'd6}: tr_hit[5] <= 1'b1;
      {3'd6,3'd0}: tr_hit[6] <= 1'b1;  {3'd1,3'd6}: tr_hit[7] <= 1'b1;
      {3'd2,3'd4}: tr_hit[8] <= 1'b1;
      default: ;
    endcase
    if (wake_req && (state == 3'd1 || state == 3'd2)) sc_wake_in_down <= 1'b1;
    prev <= state;
  end
  always @(negedge rst_n) if ($time > 0 && pwr_ack === 1'b0) sc_reset_while_off = 1'b1;

  // ---------------- checkers ----------------
  integer x_cycles = 0, lost_wakes = 0, wait_cyc = 0;
  reg     waiting = 0;
  always @(posedge clk) if (rst_n === 1'b1) begin
    if (^data_iso === 1'bx) begin
      x_cycles = x_cycles + 1;
      if (x_cycles == 1) $display("%0d ns: X crosses the isolation boundary (iso_en = %b)", $time, iso_en);
    end
    // every wake request must bring the domain back to RUN within 15 cycles
    if (wake_req) begin waiting = 1; wait_cyc = 0; end
    else if (waiting) begin
      if (state == 3'd0 && !iso_en) waiting = 0;
      else if (wait_cyc == 15) begin
        lost_wakes = lost_wakes + 1; waiting = 0;
        $display("%0d ns: wake request not served after 15 cycles (state = %0d)", $time, state);
      end else wait_cyc = wait_cyc + 1;
    end
  end

  task pulse_sleep; begin @(negedge clk) sleep_req = 1'b1; @(negedge clk) sleep_req = 1'b0; end endtask
  task pulse_wake;  begin @(negedge clk) wake_req  = 1'b1; @(negedge clk) wake_req  = 1'b0; end endtask

  integer k, ns, nt;
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
    rst_n = 1'b0;
    #12 rst_n = 1'b1;
    #40;
    for (k = 0; k < 2; k = k + 1) begin               // directed: sleep, wait, wake
      pulse_sleep; #60; pulse_wake; #120;
    end
    if (TEST == 1) begin
      pulse_sleep; #10; pulse_wake; #150;              // wake while still in ISO
      pulse_sleep; #30; pulse_wake; #150;              // wake in OFF
      pulse_sleep; #60;                                // reset while the domain is off
      @(negedge clk) rst_n = 1'b0; #20 rst_n = 1'b1; #150;
    end
    ns = 0; nt = 0;
    for (k = 0; k < 7; k = k + 1) ns = ns + st_hit[k];
    for (k = 0; k < 9; k = k + 1) nt = nt + tr_hit[k];
    $display("TEST=%0d BUG=%0d  coverage: states %0d/7  transitions %0d/9  wake-in-power-down %0d/1  reset-while-off %0d/1",
             TEST, BUG, ns, nt, sc_wake_in_down, sc_reset_while_off);
    $display("TEST=%0d BUG=%0d  checks:   lost wakes %0d   cycles with X past isolation %0d", TEST, BUG, lost_wakes, x_cycles);
    $finish;
  end
endmodule
